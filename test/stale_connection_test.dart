// A server restart leaves dead connections behind: sign-in must still work,
// and the app settings must be asked for again.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';
import 'package:ptglobal_app/core/providers.dart';

/// Fails the first [broken] requests the way a dead pooled connection does.
class _Flaky implements HttpClientAdapter {
  _Flaky(this.broken);
  int broken;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls++;
    if (broken > 0) {
      broken--;
      throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionError,
        message: 'Connection closed before full header was received',
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'ok',
        'data': {'token': 't'},
      }),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Flaky adapter) => ApiClient(
  readToken: () => null,
  dio: Dio(BaseOptions(baseUrl: 'http://x/api/v1', validateStatus: (_) => true))
    ..httpClientAdapter = adapter,
);

void main() {
  test('sign-in survives several dead connections in a row', () async {
    final server = _Flaky(3);
    final r = await _client(
      server,
    ).post('/auth/login', body: {'login': 'a@b.test', 'password': 'x'});
    expect(r.data['token'], 't');
    expect(server.calls, 4);
  });

  test('it still gives up, and says so, when the server stays unreachable', () {
    final server = _Flaky(99);
    expect(
      _client(server).post('/auth/login', body: {'login': 'a'}),
      throwsA(
        isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network),
      ),
    );
  });

  test('a payment is never sent twice behind the student\'s back', () async {
    final server = _Flaky(1);
    await expectLater(
      _client(server).post('/contests/c/pay', body: {'gateway': 'razorpay'}),
      throwsA(isA<ApiException>()),
    );
    expect(server.calls, 1);
  });

  test('settings that failed to load are asked for again', () async {
    final server = _Flaky(99);
    final container = ProviderContainer(
      overrides: [apiProvider.overrideWithValue(_client(server))],
    );
    addTearDown(container.dispose);
    expect(await container.read(appConfigProvider.future), isEmpty);
    // Server back up: the next ask (the provider schedules one) gets the
    // real settings instead of the remembered empty map.
    server.broken = 0;
    container.invalidate(appConfigProvider);
    expect((await container.read(appConfigProvider.future))['token'], 't');
  });
}
