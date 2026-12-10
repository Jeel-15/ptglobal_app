import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../config/env.dart';
import '../util/json.dart';
import 'api_exception.dart';

/// Parsed `{ success, message, data, meta }` envelope.
class ApiEnvelope {
  const ApiEnvelope({required this.message, required this.data, this.meta});
  final String message;
  final Map<String, dynamic> data;
  final Map<String, dynamic>? meta;
}

typedef TokenReader = String? Function();

/// One HTTP client for the whole app.
///  * Bearer injection, envelope unwrap, error normalisation.
///  * 401 -> [onUnauthorized] (session logs out).
///  * GET: one automatic retry on network errors, identical in-flight GETs
///    are shared (double taps / rebuilds never double the load).
///  * Cancel tokens for search-as-you-type.
class ApiClient {
  ApiClient({
    required this.readToken,
    this.onUnauthorized,
    this.onForbidden,
    this.onInactive,
    Dio? dio,
  }) : _dio =
           dio ??
           (Dio(
               BaseOptions(
                 baseUrl: Env.apiBase,
                 connectTimeout: const Duration(seconds: 12),
                 sendTimeout: const Duration(seconds: 30),
                 receiveTimeout: const Duration(seconds: 25),
                 headers: {
                   'Accept': 'application/json',
                   // ngrok free tunnels otherwise answer with an HTML warning page.
                   if (Env.devTools) 'ngrok-skip-browser-warning': 'true',
                 },
                 validateStatus: (_) => true, // every status is mapped below
               ),
             )
             ..httpClientAdapter = IOHttpClientAdapter(
               // Pooled connections are dropped after 4 seconds idle. A server that
               // restarted, or a phone that changed network, would otherwise leave
               // dead connections that each fail one request before being replaced.
               createHttpClient: () =>
                   HttpClient()..idleTimeout = const Duration(seconds: 4),
             ));

  final Dio _dio;

  /// Developer screen: re-point every later request at another server.
  void setBaseUrl(String url) => _dio.options.baseUrl = url;
  final TokenReader readToken;
  final void Function()? onUnauthorized;

  /// 403 on a signed-in call: the person's role may have changed on the
  /// website, so the session asks the server for the permissions again.
  final void Function()? onForbidden;

  /// 401 with code `inactive`: the account was switched off after sign-in.
  /// Called with the server's words, just before [onUnauthorized].
  final void Function(String message)? onInactive;
  final Map<String, Future<ApiEnvelope>> _inflight = {};

  static const _publicPaths = ['/auth/login', '/auth/otp/', '/auth/forgot'];

  /// Requests that are harmless to send twice when the connection could not be
  /// used at all (sign-in, asking for a code, forgot password).
  static bool _safeToRepeat(String method, String path) =>
      method == 'GET' ||
      path.startsWith('/auth/login') ||
      path.startsWith('/auth/otp/request') ||
      path.startsWith('/auth/forgot');

  Future<ApiEnvelope> get(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancel,
  }) {
    final key = '$path?${_stable(query)}|${readToken() ?? ''}';
    if (cancel == null && _inflight.containsKey(key)) return _inflight[key]!;
    final f = _send('GET', path, query: query, cancel: cancel, retry: true);
    if (cancel == null) {
      _inflight[key] = f;
      f.then<void>((_) {}, onError: (_) {}).whenComplete(() {
        _inflight.remove(key);
      });
    }
    return f;
  }

  Future<ApiEnvelope> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<ApiEnvelope> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<ApiEnvelope> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<ApiEnvelope> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  /// Multipart upload (avatar, contest entry, a story with its cover). The
  /// file is optional; [fields] are sent beside it.
  Future<ApiEnvelope> upload(
    String path, {
    String? field,
    String? filePath,
    String? fileName,
    Map<String, dynamic> fields = const {},

    /// More files, by field name: {field: path} (a page with several images).
    Map<String, String> files = const {},
  }) async {
    final form = FormData.fromMap({
      ...fields,
      if (field != null && filePath != null)
        field: await MultipartFile.fromFile(filePath, filename: fileName),
      for (final e in files.entries)
        e.key: await MultipartFile.fromFile(e.value),
    });
    final token = readToken();
    try {
      final res = await _dio.post<Object?>(
        path,
        data: form,
        options: Options(
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          sendTimeout: const Duration(seconds: 60),
        ),
      );
      return _handle(res, path);
    } on DioException catch (e) {
      throw ApiException(
        kind: ApiErrorKind.network,
        message: e.message ?? 'Upload failed',
      );
    }
  }

  /// Authenticated file download (certificate PDF, brochure).
  Future<void> download(String path, String savePath) async {
    final token = readToken();
    try {
      final res = await _dio.download(
        path,
        savePath,
        options: Options(
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
        ),
      );
      final code = res.statusCode ?? 0;
      if (code < 200 || code >= 300) {
        // The "file" is really the server's JSON error: show its message and
        // never leave it behind pretending to be a PDF.
        final reason = await _takeErrorBody(savePath);
        throw ApiException(
          kind: code == 403 ? ApiErrorKind.forbidden : ApiErrorKind.notFound,
          message: reason ?? 'This file is not available yet.',
          status: code,
        );
      }
    } on DioException catch (e) {
      throw ApiException(
        kind: ApiErrorKind.network,
        message: e.message ?? 'Download failed',
      );
    }
  }

  static Future<String?> _takeErrorBody(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      String? message;
      if (await file.length() < 20000) {
        try {
          final j = jsonDecode(await file.readAsString());
          // Only the app's own envelope; framework errors name server classes.
          if (j is Map && j['success'] == false) message = asStr(j['message']);
        } catch (_) {}
      }
      await file.delete();
      return message;
    } catch (_) {
      return null;
    }
  }

  String _stable(Map<String, dynamic>? q) {
    if (q == null || q.isEmpty) return '';
    final keys = q.keys.toList()..sort();
    return keys.map((k) => '$k=${q[k]}').join('&');
  }

  Future<ApiEnvelope> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    CancelToken? cancel,
    bool retry = false,
  }) async {
    final token = readToken();
    final opts = Options(
      method: method,
      headers: {
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        if (body != null) 'Content-Type': 'application/json',
      },
    );
    var attempt = 0;
    while (true) {
      attempt++;
      try {
        final res = await _dio.request<Object?>(
          path,
          queryParameters: query,
          data: body,
          options: opts,
          cancelToken: cancel,
        );
        return _handle(res, path);
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel) rethrow;
        // A connection that could not be used (stale, reset): try again on a
        // fresh one, a few times, before telling the person.
        final dead =
            e.type == DioExceptionType.connectionError &&
            attempt < 4 &&
            _safeToRepeat(method, path);
        if (dead || (retry && attempt < 2)) {
          await Future<void>.delayed(const Duration(milliseconds: 450));
          continue;
        }
        final timeout =
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout;
        throw ApiException(
          kind: timeout ? ApiErrorKind.timeout : ApiErrorKind.network,
          message: e.message ?? 'Network error',
        );
      }
    }
  }

  ApiEnvelope _handle(Response<Object?> res, String path) {
    final status = res.statusCode ?? 0;
    final raw = res.data;
    final body = raw is Map ? Map<String, dynamic>.from(raw) : const {};
    if (status >= 200 && status < 300 && body['success'] != false) {
      final d = body['data'];
      return ApiEnvelope(
        message: asStr(body['message']) ?? '',
        data: d is Map ? Map<String, dynamic>.from(d) : {'items': d},
        meta: body['meta'] is Map ? asMap(body['meta']) : null,
      );
    }
    final errs = <String, List<String>>{};
    final e = body['errors'];
    if (e is Map) {
      e.forEach((k, v) {
        errs['$k'] = v is List ? [for (final s in v) '$s'] : ['$v'];
      });
    }
    final msg =
        asStr(body['message']) ??
        (errs.isNotEmpty ? errs.values.first.first : 'Request failed');
    if (status == 401 && !_publicPaths.any(path.startsWith)) {
      if (asStr(body['code']) == 'inactive') onInactive?.call(msg);
      onUnauthorized?.call();
    }
    // The website logs the person out when their campus is rejected or
    // suspended after sign-in; a token has no session, so the app does it.
    if (status == 403 && asStr(body['code']) == 'campus_blocked') {
      onUnauthorized?.call();
    } else if (status == 403 && !_publicPaths.any(path.startsWith)) {
      onForbidden?.call();
    }
    throw ApiException(
      kind: switch (status) {
        401 => ApiErrorKind.unauthenticated,
        403 => ApiErrorKind.forbidden,
        404 => ApiErrorKind.notFound,
        409 => ApiErrorKind.conflict,
        422 => ApiErrorKind.validation,
        429 => ApiErrorKind.throttled,
        >= 500 => ApiErrorKind.server,
        _ => ApiErrorKind.unknown,
      },
      message: msg,
      status: status,
      code: asStr(body['code']),
      errors: errs,
      data: asMap(body['data']),
    );
  }
}
