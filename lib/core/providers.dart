import 'dart:async';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session/auth_models.dart';
import 'network/api_client.dart';
import 'storage/api_cache.dart';
import 'storage/token_storage.dart';
import 'util/json.dart';

/// Overridden in main() once SharedPreferences is ready.
final prefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError('prefsProvider must be overridden'),
);

final tokenStorageProvider = Provider<TokenStorage>((_) => TokenStorage());

final cacheProvider = Provider<ApiCache>(
  (ref) => ApiCache(ref.watch(prefsProvider)),
);

final apiProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    readToken: () => ref.read(sessionProvider).token,
    onUnauthorized: () => ref.read(sessionProvider.notifier).expire(),
  ),
);

// ---------------------------------------------------------------- session

class SessionState {
  const SessionState({this.token, this.user, this.expired = false});
  final String? token;
  final AuthUser? user;

  /// True when a 401 forced the user out (show a gentle "signed out" note).
  final bool expired;

  bool get signedIn => token != null && user != null;
}

class SessionNotifier extends Notifier<SessionState> {
  static const _userKey = 'session_user';

  @override
  SessionState build() => const SessionState();

  /// Called once before runApp: token from Keystore, user from prefs, so the
  /// first frame already knows where to go (no spinner, works offline).
  Future<void> restore() async {
    final token = await ref.read(tokenStorageProvider).read();
    AuthUser? user;
    try {
      final raw = ref.read(prefsProvider).getString(_userKey);
      if (raw != null) {
        user = AuthUser.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      }
    } catch (_) {}
    if (token != null && user != null) {
      ref.read(cacheProvider).setScope('u${user.id}');
      state = SessionState(token: token, user: user);
      unawaited(_revalidate());
    } else if (token != null) {
      await ref.read(tokenStorageProvider).clear();
    }
  }

  DateTime _lastCheck = DateTime.now();

  /// The website looks at a person's role on every page. The app keeps the
  /// permissions it was given, so it asks again when it comes back to the
  /// front after a few minutes away (a role changed meanwhile shows at once).
  Future<void> refreshIfStale([
    Duration after = const Duration(minutes: 3),
  ]) async {
    if (!state.signedIn) return;
    if (DateTime.now().difference(_lastCheck) < after) return;
    await _revalidate();
  }

  /// Silently confirms the token is still valid and refreshes the profile
  /// line. Offline errors are ignored: the cached session keeps working.
  Future<void> _revalidate() async {
    _lastCheck = DateTime.now();
    try {
      final r = await ref.read(apiProvider).get('/auth/me');
      final u = AuthUser.fromJson(asMap(r.data['user'] ?? r.data));
      if (state.signedIn) await _setUser(u);
    } catch (_) {}
  }

  /// Profile edits / avatar changes keep the header and Home in sync.
  Future<void> updateUser(AuthUser u) => _setUser(u);

  Future<void> _setUser(AuthUser u) async {
    state = SessionState(token: state.token, user: u);
    await ref.read(prefsProvider).setString(_userKey, jsonEncode(u.toJson()));
  }

  Future<void> signIn(AuthResult r) async {
    await ref.read(tokenStorageProvider).write(r.token);
    ref.read(cacheProvider).setScope('u${r.user.id}');
    state = SessionState(token: r.token, user: r.user);
    await ref
        .read(prefsProvider)
        .setString(_userKey, jsonEncode(r.user.toJson()));
  }

  Future<void> signOut() async {
    try {
      await ref.read(apiProvider).post('/auth/logout');
    } catch (_) {}
    await _clear();
  }

  /// Drop the local session without calling the server (used when the API
  /// base URL changes: the old token is meaningless on the new server).
  Future<void> clearLocal() => _clear();

  /// 401 from any call.
  Future<void> expire() async {
    if (!state.signedIn) return;
    await _clear(expired: true);
  }

  Future<void> _clear({bool expired = false}) async {
    await ref.read(tokenStorageProvider).clear();
    await ref.read(prefsProvider).remove(_userKey);
    await ref.read(cacheProvider).clearAll();
    ref.read(cacheProvider).setScope('anon');
    state = SessionState(expired: expired);
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);

/// Students take part in contests, events and the cart; school and college
/// staff only read them (as on the website).
final isStudentProvider = Provider<bool>(
  (ref) => ref.watch(sessionProvider.select((s) => s.user?.isStudent ?? true)),
);
