import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/env.dart';

/// Developer-only settings (hidden screen, see `dev_settings_screen.dart`).
///
/// REMOVE FOR PRODUCTION: build with `--dart-define=DEV_TOOLS=false` (the whole
/// feature is then dead code and tree-shaken), or delete the `lib/dev/` folder
/// together with its three call sites (main.dart, sign_in_screen.dart,
/// help_section.dart — search for `Dev`).
class DevConfig {
  DevConfig._();

  static const _key = 'dev.api_base_url';
  // The build default that was active when the override was saved.
  static const _builtKey = 'dev.api_base_built_with';

  /// Called once at startup, before any API client is created.
  static void applySaved(SharedPreferences prefs) {
    if (!Env.devTools) return;
    try {
      // A build that points somewhere new wins over an older saved override
      // (otherwise a stale LAN/ngrok address would silently stick forever).
      if (prefs.getString(_builtKey) != Env.buildApiBase) {
        prefs.remove(_key);
        prefs.remove(_builtKey);
        return;
      }
      Env.setApiOverride(prefs.getString(_key));
    } catch (_) {}
  }

  static String? saved(SharedPreferences prefs) => prefs.getString(_key);

  static Future<void> save(SharedPreferences prefs, String? url) async {
    if (url == null || url.isEmpty) {
      await prefs.remove(_key);
      await prefs.remove(_builtKey);
    } else {
      await prefs.setString(_key, url);
      await prefs.setString(_builtKey, Env.buildApiBase);
    }
  }

  /// Accepts what people actually paste: `abcd.ngrok-free.app`,
  /// `https://abcd.ngrok-free.app/`, `192.168.0.5:8000`, a full `/api/v1` URL.
  /// Returns a clean base URL ending in `/api/v1` (or whatever path was given).
  static String normalize(String raw) {
    var v = raw.trim();
    if (v.isEmpty) throw const FormatException('Enter a URL');
    if (!v.contains('://')) {
      final local = RegExp(
        r'^(localhost|127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)',
      ).hasMatch(v);
      v = '${local ? 'http' : 'https'}://$v';
    }
    final u = Uri.tryParse(v);
    if (u == null || u.host.isEmpty) {
      throw const FormatException('That is not a valid URL');
    }
    var path = u.path.replaceAll(RegExp(r'/+$'), '');
    if (path.isEmpty || path == '/api') path = '/api/v1';
    return Uri(
      scheme: u.scheme,
      host: u.host,
      port: u.hasPort ? u.port : null,
      path: path,
    ).toString();
  }

  /// `GET {base}/health` — tells the developer in one tap whether the URL works.
  static Future<ProbeResult> probe(String base) async {
    final sw = Stopwatch()..start();
    try {
      final r = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (_) => true,
          headers: {
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
          },
        ),
      ).get<dynamic>('$base/health');
      sw.stop();
      final data = r.data;
      final ok = r.statusCode == 200 && data is Map && data['success'] == true;
      return ProbeResult(
        ok: ok,
        message: ok
            ? 'Connected · ${data['message'] ?? 'API is up'} · ${sw.elapsedMilliseconds} ms'
            : 'HTTP ${r.statusCode} - ${_short(data)}',
      );
    } on DioException catch (e) {
      return ProbeResult(
        ok: false,
        message: switch (e.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout => 'Timed out - is the server up?',
          DioExceptionType.connectionError =>
            'Cannot reach the server (check URL, Wi-Fi, adb reverse / ngrok)',
          _ => e.message ?? 'Request failed',
        },
      );
    } catch (e) {
      return ProbeResult(ok: false, message: '$e');
    }
  }

  static String _short(Object? d) {
    final s = '$d'.replaceAll(RegExp(r'\s+'), ' ');
    return s.length > 90 ? '${s.substring(0, 90)}…' : s;
  }
}

class ProbeResult {
  const ProbeResult({required this.ok, required this.message});
  final bool ok;
  final String message;
}
