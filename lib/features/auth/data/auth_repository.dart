import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../../../core/session/auth_models.dart';

/// S1 - Auth. Maps 1:1 to /auth/* in docs/mobile-app/03-API-CONTRACT.
final authRepoProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiProvider)),
);

class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  static const deviceName = 'PTGLOBALEDU mobile';

  /// Throws [ApiException]; `code == 'otp_required'` means the account must
  /// verify its email first (see `data['email']`, `data['purpose']`).
  Future<AuthResult> login(String login, String password) async {
    final r = await _api.post(
      '/auth/login',
      body: {'login': login, 'password': password, 'device_name': deviceName},
    );
    return _result(r);
  }

  /// Returns the seconds the server wants us to wait before asking again.
  Future<int> requestOtp(String login, {String purpose = 'register'}) async {
    final r = await _api.post(
      '/auth/otp/request',
      body: {'login': login, 'purpose': purpose},
    );
    return asInt(r.data['resend_seconds']) ?? 45;
  }

  Future<AuthResult> verifyOtp(
    String login,
    String otp, {
    String purpose = 'register',
  }) async {
    final r = await _api.post(
      '/auth/otp/verify',
      body: {
        'login': login,
        'otp': otp,
        'purpose': purpose,
        'device_name': deviceName,
      },
    );
    return _result(r);
  }

  /// Signed in when the account exists; otherwise the details to start sign-up.
  Future<({AuthResult? session, String name, String email})> socialLogin(
    String provider,
    String token,
  ) async {
    final r = await _api.post(
      '/auth/social/$provider',
      body: {'token': token, 'device_name': deviceName},
    );
    final registered = asBool(r.data['registered']);
    return (
      session: registered ? _result(r) : null,
      name: asStr(r.data['name']) ?? '',
      email: asStr(r.data['email']) ?? '',
    );
  }

  /// A social sign-up is signed in at once (returns the session); an email
  /// sign-up returns null and a code has been emailed.
  Future<AuthResult?> register(Map<String, dynamic> body) async {
    final r = await _api.post(
      '/auth/register',
      body: {...body, 'device_name': deviceName},
    );
    return asStr(r.data['token']) == null ? null : _result(r);
  }

  /// Returns the seconds to wait before the code may be sent again.
  Future<int> forgotPassword(String email) async {
    final r = await _api.post('/auth/forgot-password', body: {'email': email});
    return asInt(r.data['resend_seconds']) ?? 45;
  }

  /// Verifies the reset OTP; the server then allows one password reset.
  Future<void> verifyResetOtp(String email, String otp) => _api.post(
    '/auth/otp/verify',
    body: {
      'login': email,
      'otp': otp,
      'purpose': 'reset',
      'device_name': deviceName,
    },
  );

  Future<void> resetPassword(String email, String password) => _api.post(
    '/auth/reset-password',
    body: {
      'email': email,
      'password': password,
      'password_confirmation': password,
    },
  );

  Future<void> changePassword(String current, String password) => _api.post(
    '/auth/change-password',
    body: {
      'current_password': current,
      'password': password,
      'password_confirmation': password,
    },
  );

  Future<void> deleteAccount(String password) =>
      _api.delete('/auth/account', body: {'password': password});

  /// Fixes the email of a sign-up that is not verified yet; a new code is sent
  /// there. Returns the stored address.
  Future<String> updateOtpEmail(
    String login,
    String password,
    String email,
  ) async {
    final r = await _api.post(
      '/auth/otp/update-email',
      body: {'login': login, 'password': password, 'email': email},
    );
    return asStr(r.data['email']) ?? email;
  }

  Future<AuthUser> me() async {
    final r = await _api.get('/auth/me');
    return AuthUser.fromJson(asMap(r.data['user'] ?? r.data));
  }

  Future<void> logout() => _api.post('/auth/logout');

  AuthResult _result(ApiEnvelope r) {
    final token = asStr(r.data['token']);
    if (token == null) {
      throw ApiException(
        kind: ApiErrorKind.unknown,
        message: 'Sign-in did not return a session. Please try again.',
      );
    }
    return AuthResult(token, AuthUser.fromJson(asMap(r.data['user'])));
  }
}
