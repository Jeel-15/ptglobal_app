import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access token lives in the Keystore/Keychain only.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? s])
    : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _k = 'access_token';

  Future<String?> read() async {
    try {
      return await _s.read(key: _k);
    } catch (_) {
      return null; // corrupted keystore -> treat as signed out
    }
  }

  Future<void> write(String token) => _s.write(key: _k, value: token);

  Future<void> clear() async {
    try {
      await _s.delete(key: _k);
    } catch (_) {}
  }
}
