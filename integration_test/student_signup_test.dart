// End to end on a real phone against the LOCAL backend:
// new college sign-up -> emailed code -> app -> contact form -> delete account.
//
// flutter test integration_test/student_signup_test.dart -d <device>
//   --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//
// It creates a new account each run and deletes it at the end.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/features/auth/data/auth_repository.dart';
import 'package:ptglobal_app/core/util/json.dart';
import 'package:ptglobal_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _password = 'Str0ng@Pass9';

Finder _label(String s) => find.byWidgetPredicate(
  (w) => w is Text && (w.data ?? '').toLowerCase() == s.toLowerCase(),
  description: 'text "$s"',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new student signs up inside the app', (tester) async {
    expect(
      Uri.parse(Env.apiBase).host,
      anyOf('127.0.0.1', '10.0.2.2'),
      reason: 'never run the end-to-end test against a shared server',
    );
    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final email = 'e2e.signup.$stamp@example.test';
    final mobile = '7${stamp.substring(stamp.length - 9)}';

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
          .take(40)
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
      await wait(600);
      await tester.enterText(f.first, text);
      await wait(300);
      FocusManager.instance.primaryFocus?.unfocus();
      await wait(500);
    }

    Finder field(String label) => find.widgetWithText(TextField, label);

    /// Opens a campus dropdown and picks [option] (or the first entry),
    /// searching for it when [search] is given.
    Future<void> pick(String key, {String? option, String? search}) async {
      await tap(find.byKey(ValueKey('pick_$key')), settle: 1200);
      if (search != null) {
        await until(
          field('Search').evaluate().isEmpty
              ? find.byType(TextField).last
              : field('Search'),
        );
        await tester.enterText(find.byType(TextField).last, search);
        await wait(2500);
        FocusManager.instance.primaryFocus?.unfocus();
        await wait(800);
      }
      // List entries are ListTiles; "not in the list" has an add icon.
      final entries = find.byWidgetPredicate(
        (w) => w is ListTile && w.leading == null,
      );
      final target = option == null
          ? entries
          : find.widgetWithText(ListTile, option);
      await tap(target, settle: 1200);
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
    if (haveAccount.evaluate().isNotEmpty) await tap(haveAccount, settle: 2500);

    step('Google button is offered (server has Google on)');
    await until(_label('Continue with Google'));

    step('open sign-up');
    await tap(find.text('CREATE ACCOUNT'), settle: 2000);
    await type(field('Full name'), 'E2E Signup');
    await type(field('Email'), email);
    await type(field('Mobile number'), mobile);
    await type(field('Password'), _password);
    await type(field('Password again'), _password);

    step('campus');
    await pick('country', option: 'India', search: 'India');
    await pick('state', option: 'Gujarat', search: 'Gujarat');
    await pick('city');
    await pick('university', search: 'HEMCHANDRACHARYA');
    await pick('college');
    await pick('degree_level', option: 'UNDER GRADUATE (UG)');
    await pick('degree');
    await pick('major');
    await pick('semester');
    await tap(_label('I accept the Terms and Privacy Policy'));
    await tap(find.text('CREATE ACCOUNT'), settle: 1000);

    step('code screen');
    await until(_label('Check your email'), seconds: 60);
    await wait(8000); // the mail is written after the response
    final host = Uri.parse(Env.apiBase);
    final reply = await Dio().get<dynamic>(
      '${host.scheme}://${host.authority}/__e2e/otp',
    );
    final otp = asStr(asMap(reply.data)['otp']);
    expect(otp, isNotNull, reason: 'no OTP in the local log');
    await tester.enterText(find.byType(TextField).last, otp!);
    await until(find.byIcon(Icons.explore_rounded), seconds: 60);
    expect(container.read(sessionProvider).user!.email, email);
    expect(container.read(sessionProvider).user!.needsOnboarding, false);

    step('contact form');
    await tap(find.byIcon(Icons.person_rounded).last, settle: 3000);
    for (var i = 0; i < 10; i++) {
      if (_label('Contact support').evaluate().isNotEmpty) break;
      await tester.drag(find.byType(ListView).first, const Offset(0, -350));
      await wait(500);
    }
    await tap(_label('Contact support'), settle: 1500);
    await type(field('Phone'), mobile);
    await type(field('Message'), 'End to end test message.');
    await tap(find.text('SEND MESSAGE'), settle: 1000);
    await until(find.textContaining('Thanks!'));

    step('clean up: delete this account');
    await container.read(authRepoProvider).deleteAccount(_password);
    await container.read(sessionProvider.notifier).clearLocal();
    await wait(3000);
    step('done');
  });
}
