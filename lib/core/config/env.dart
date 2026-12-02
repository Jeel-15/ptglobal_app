/// Build-time environment. Override with
/// `--dart-define=API_BASE_URL=https://www.ptglobaledu.com/api/v1`.
///
/// Defaults to the shared **beta** server. For a local backend pass the
/// dart-define, or switch at runtime from the hidden Developer screen.
class Env {
  Env._();

  /// Compile-time default (`--dart-define=API_BASE_URL=...`).
  static const buildApiBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://beta.ptglobaledu.com/api/v1',
  );

  /// Hidden developer screen (`lib/dev/`). ON by default so internal/test
  /// builds can point at ngrok or a LAN server; production builds must pass
  /// `--dart-define=DEV_TOOLS=false`, which removes it from the app entirely.
  static const devTools = bool.fromEnvironment('DEV_TOOLS', defaultValue: true);

  static String? _override;

  /// Runtime base-URL override set from the developer screen (null = none).
  static String? get apiOverride => _override;
  static void setApiOverride(String? v) =>
      _override = (devTools && v != null && v.isNotEmpty) ? v : null;

  /// URL every API call uses.
  static String get apiBase => _override ?? buildApiBase;

  static Uri get _api => Uri.parse(apiBase);

  /// Website pages (privacy, terms...) live on the same host as the API.
  static String webUrl(String path) => Uri(
    scheme: _api.scheme,
    host: _api.host,
    port: _api.hasPort ? _api.port : null,
    path: path,
  ).toString();

  /// Local backends emit absolute media URLs with their own host
  /// (127.0.0.1 / *.test) which a phone cannot reach. Re-point those to the
  /// configured API host. Production URLs pass through untouched.
  static String? media(String? url) {
    if (url == null || url.isEmpty) return null;
    final u = Uri.tryParse(url);
    if (u == null || !u.hasAuthority) return url;
    const local = {'127.0.0.1', 'localhost', '10.0.2.2'};
    if (local.contains(u.host) || u.host.endsWith('.test')) {
      return u
          .replace(scheme: _api.scheme, host: _api.host, port: _api.port)
          .toString();
    }
    return url;
  }
}
