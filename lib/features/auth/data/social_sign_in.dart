import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/network/api_exception.dart';

/// Asks Google who the student is and returns the ID token our server checks.
/// Null when the student closes the account chooser.
typedef GoogleToken = Future<String?> Function(String serverClientId);

Future<void>? _initialised;

Future<String?> _googleToken(String serverClientId) async {
  final google = GoogleSignIn.instance;
  try {
    // The web client id: tokens are issued for it, and the server expects it.
    await (_initialised ??= google.initialize(serverClientId: serverClientId));
    // Always offer the account chooser, e.g. on a shared phone.
    await google.signOut();
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw _failed('no ID token');
    return token;
  } on GoogleSignInException catch (e) {
    final detail = '${e.code.name}: ${e.description}';
    if (e.code == GoogleSignInExceptionCode.canceled) {
      // Android also says "canceled" when Google refuses this app (no OAuth
      // client for its package + signing key): that must not look like nothing.
      if (isGoogleRefusal(e.description)) throw _notSetUp(detail);
      return null;
    }
    throw _failed(detail);
  } on ApiException {
    rethrow;
  } catch (e) {
    _initialised = null;
    throw _failed('$e');
  }
}

/// True when a "canceled" is really Google rejecting the app.
bool isGoogleRefusal(String? description) {
  final d = (description ?? '').toLowerCase();
  return d.contains('reauth') ||
      d.contains('[16]') ||
      d.contains('[10]') ||
      d.contains('28444') ||
      d.contains('developer console');
}

ApiException _notSetUp(String detail) => ApiException(
  kind: ApiErrorKind.unknown,
  message:
      'Google sign-in is not set up for this app yet. Use your email and '
      'password, or "Forgot password" to create one.',
  code: detail,
);

ApiException _failed(String detail) => ApiException(
  kind: ApiErrorKind.unknown,
  message: 'Google sign-in did not work on this phone. Use email instead.',
  code: detail,
);

/// Replaced in tests.
final googleTokenProvider = Provider<GoogleToken>((_) => _googleToken);
