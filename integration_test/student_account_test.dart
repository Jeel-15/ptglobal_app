// End to end on a real phone against the LOCAL backend (tool/local_router.php):
// forgot password -> new password -> sign in -> edit profile -> sign out.
//
// flutter test integration_test/student_account_test.dart -d <device>
//   --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   --dart-define=E2E_EMAIL=... --dart-define=E2E_PASSWORD=...
//
// The password is changed back at the end.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/util/json.dart';
import 'package:ptglobal_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _email = String.fromEnvironment('E2E_EMAIL');
const _password = String.fromEnvironment('E2E_PASSWORD');
const _newPassword = 'Changed@67890';

Finder _label(String s) => find.byWidgetPredicate(
  (w) => w is Text && (w.data ?? '').toLowerCase() == s.toLowerCase(),
  description: 'text "$s"',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('forgot password, sign in, edit profile', (tester) async {
    expect(
      Uri.parse(Env.apiBase).host,
      anyOf('127.0.0.1', '10.0.2.2'),
      reason: 'never run the end-to-end test against a shared server',
    );

    Future<void> wait(int ms) async {
      for (var t = 0; t < ms; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> until(Finder f, {int seconds = 40}) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (f.evaluate().isNotEmpty) return;
      }
      final seen = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .take(30)
          .join(' | ');
      fail('Timed out waiting for $f. On screen: $seen');
    }

    Future<void> tap(Finder f, {int settle = 700}) async {
      await until(f);
      await tester.ensureVisible(f.first);
      await wait(300);
      await tester.tap(f.first, warnIfMissed: false);
      await wait(settle);
    }

    Future<void> type(Finder f, String text) async {
      await until(f);
      await tester.ensureVisible(f.first);
      await wait(300);
      await tester.tap(f.first, warnIfMissed: false);
      await wait(700);
      await tester.enterText(f.first, text);
      await wait(300);
      FocusManager.instance.primaryFocus?.unfocus();
      await wait(600);
    }

    void step(String s) => debugPrint('E2E > $s');

    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [prefsProvider.overrideWithValue(prefs)],
    );
    await container.read(sessionProvider.notifier).restore();
    await container.read(sessionProvider.notifier).clearLocal();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PtgApp()),
    );

    final haveAccount = _label('I already have an account');
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (haveAccount.evaluate().isNotEmpty ||
          _label('Sign in').evaluate().isNotEmpty) {
        break;
      }
    }
    if (haveAccount.evaluate().isNotEmpty) await tap(haveAccount, settle: 1500);
    await until(find.byType(TextField));

    // ------------------------------------------------------------ forgot
    step('forgot password');
    await tap(_label('Forgot password?'), settle: 1500);
    await until(_label('Send code'));
    await type(find.byType(TextField), _email);
    await tap(_label('Send code'));
    await until(_label('Enter the code'), seconds: 60);

    final host = Uri.parse(Env.apiBase);
    final reply = await Dio().get<dynamic>(
      '${host.scheme}://${host.authority}/__e2e/otp',
    );
    final otp = asStr(asMap(reply.data)['otp']);
    expect(otp, isNotNull, reason: 'no OTP in the local log');

    step('wrong code is refused');
    await type(find.byType(TextField), otp == '000000' ? '111111' : '000000');
    await tap(_label('Verify'), settle: 8000);
    expect(_label('Enter the code'), findsOneWidget);

    step('right code');
    await type(find.byType(TextField), otp!);
    await tap(_label('Verify'));
    await until(_label('New password'), seconds: 60);

    step('too short password is refused');
    await type(find.byType(TextField), 'abc');
    await tap(_label('Change password'), settle: 8000);
    expect(_label('All set!'), findsNothing);

    step('new password');
    await type(find.byType(TextField), _newPassword);
    await tap(_label('Change password'));
    await until(_label('All set!'), seconds: 60);
    await tap(_label('Back to sign in'), settle: 1500);

    // ------------------------------------------------------------ sign in
    step('old password no longer works');
    await type(find.byType(TextField).at(0), _email);
    await type(find.byType(TextField).at(1), _password);
    await tap(_label('Sign in'), settle: 500);
    await until(find.textContaining('do not match'), seconds: 30);

    step('sign in with the new password');
    await type(find.byType(TextField).at(1), _newPassword);
    await tap(_label('Sign in'), settle: 2000);
    await until(find.byIcon(Icons.explore_rounded));

    // ------------------------------------------------------------ profile
    step('edit profile');
    await tap(find.byIcon(Icons.person_rounded).last, settle: 3000);
    for (var i = 0; i < 5 && _label('Edit profile').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -450));
      await wait(500);
    }
    await tap(_label('Edit profile'), settle: 2500);
    for (var i = 0; i < 200; i++) {
      if (find.byType(TextField).evaluate().length >= 2) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
    step(
      'editor fields: ${find.byType(TextField).evaluate().length}; texts: '
      '${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().take(12).join(' | ')}',
    );
    final name = 'E2E Student ${DateTime.now().minute}';
    await type(find.byType(TextField).at(0), name);
    // Found by keyboard type: with the keyboard open, positions shift.
    await type(
      find.byWidgetPredicate(
        (w) => w is TextField && w.keyboardType == TextInputType.number,
      ),
      '9000000001',
    );
    for (var i = 0; i < 12 && _label('Save').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await wait(400);
    }
    await tap(_label('Save'), settle: 1000);
    for (var i = 0; i < 300 && _label('Save').evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await wait(3000);
    step('session name: ${container.read(sessionProvider).user?.name}');
    expect(_label('Save'), findsNothing, reason: 'the editor should close');

    final api = container.read(apiProvider);
    final profile = await api.get('/profile');
    expect('${profile.data}', contains(name));

    // ------------------------------------------------------------ restore
    step('restore the password');
    await api.post(
      '/auth/change-password',
      body: {
        'current_password': _newPassword,
        'password': _password,
        'password_confirmation': _password,
      },
    );

    step('sign out');
    await container.read(sessionProvider.notifier).signOut();
    await wait(3000);
    expect(container.read(sessionProvider).signedIn, false);
  });
}
