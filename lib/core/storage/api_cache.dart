import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Tiny stale-while-revalidate disk cache for read-mostly screens
/// (dashboard, first page of contests). Keys are scoped per user so one
/// account never sees another's data. Failures never break the app.
class ApiCache {
  ApiCache(this._prefs);
  final SharedPreferences _prefs;
  String _scope = 'anon';
  final Map<String, Map<String, dynamic>> _mem = {};

  void setScope(String scope) {
    _scope = scope;
    _mem.clear();
  }

  String _k(String key) => 'c:$_scope:$key';

  Map<String, dynamic>? read(String key) {
    final k = _k(key);
    final m = _mem[k];
    if (m != null) return m;
    try {
      final s = _prefs.getString(k);
      if (s == null) return null;
      final j = jsonDecode(s);
      if (j is Map) {
        final v = Map<String, dynamic>.from(j);
        _mem[k] = v;
        return v;
      }
    } catch (_) {}
    return null;
  }

  Future<void> write(String key, Map<String, dynamic> value) async {
    final k = _k(key);
    _mem[k] = value;
    try {
      await _prefs.setString(k, jsonEncode(value));
    } catch (_) {}
  }

  /// Removes every cached entry (logout).
  Future<void> clearAll() async {
    _mem.clear();
    for (final k
        in _prefs.getKeys().where((k) => k.startsWith('c:')).toList()) {
      await _prefs.remove(k);
    }
  }
}
