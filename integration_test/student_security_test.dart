// End to end on a real phone against the LOCAL backend:
// unfinished profile gate -> complete it -> change password -> delete account.
//
// Needs a THROW-AWAY account whose only missing campus detail is the semester.
// It is deleted by this test.
//
// flutter test integration_test/student_security_test.dart -d <device>
//   --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   --dart-define=E2E_EMAIL=... --dart-define=E2E_PASSWORD=...
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/core/providers.dart';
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

  testWidgets('finish profile, change password, delete account', (
    tester,
  ) async {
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

    String onScreen() => find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .whereType<String>()
        .take(30)
        .join(' | ');

    Future<void> until(Finder f, {int seconds = 40}) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (f.evaluate().isNotEmpty) return;
      }
      fail('Timed out waiting for $f. On screen: ${onScreen()}');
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

    /// Scrolls the top-most list until [f] is built.
    Future<void> scrollTo(Finder f) async {
      for (var i = 0; i < 15 && f.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -350));
        await wait(400);
      }
      await until(f);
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

    step('sign in with an unfinished profile');
    await type(find.byType(TextField).at(0), _email);
    await type(find.byType(TextField).at(1), _password);
    await tap(_label('Sign in'), settle: 2000);
    await until(_label('One last step'));
    expect(find.byIcon(Icons.explore_rounded), findsNothing);

    step('save without the semester is refused');
    await tap(_label('Complete profile'), settle: 2500);
    await until(_label('Edit profile'));
    await scrollTo(_label('Save'));
    await tap(_label('Save'), settle: 1500);
    await until(find.textContaining('fill the highlighted'));

    step('choose the semester and save');
    final select = _label('Select');
    for (var i = 0; i < 10 && select.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, 250));
      await wait(400);
    }
    await tap(select, settle: 3000);
    await tap(find.byType(ListTile), settle: 1500);
    await scrollTo(_label('Save'));
    await tap(_label('Save'), settle: 1000);
    await until(find.byIcon(Icons.explore_rounded), seconds: 60);
    expect(container.read(sessionProvider).user!.needsOnboarding, false);

    step('open account & security');
    await tap(find.byIcon(Icons.person_rounded).last, settle: 3000);
    for (var i = 0; i < 8; i++) {
      if (_label('Account & security').evaluate().isNotEmpty) break;
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await wait(500);
    }
    await tap(_label('Account & security'), settle: 1500);

    Finder field(String label) => find.widgetWithText(TextField, label);
    Future<void> changeWith(String current) async {
      for (final (label, value) in [
        ('Current password', current),
        ('New password', _newPassword),
        ('New password again', _newPassword),
      ]) {
        await scrollTo(field(label));
        await type(field(label), value);
      }
      // The button label is upper case; the heading is not.
      await scrollTo(find.text('CHANGE PASSWORD'));
      await tap(find.text('CHANGE PASSWORD'), settle: 500);
    }

    step('wrong current password is refused');
    await changeWith('not-my-password');
    await until(find.textContaining('Current password is incorrect'));

    step('change the password');
    await changeWith(_password);
    await until(find.textContaining('Password changed'));
    // Let the message leave before tapping what it covers.
    await wait(6000);

    step('delete the account');
    await scrollTo(_label('Delete my account'));
    await tap(_label('Delete my account'), settle: 1500);
    await type(find.byType(TextField).last, _newPassword);
    await tap(_label('Delete forever'), settle: 1000);
    await until(_label('I already have an account'), seconds: 60);
    expect(container.read(sessionProvider).signedIn, false);
    step('done');
  });
}
