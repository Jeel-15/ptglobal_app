// End to end on a real phone against the LOCAL backend:
// sign in -> register for a contest -> take every question type ->
// lose the network in the middle -> submit -> result -> sign out.
//
// flutter test integration_test/student_exam_test.dart -d <device>
//   --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
//   --dart-define=E2E_EMAIL=... --dart-define=E2E_PASSWORD=...
//   --dart-define=E2E_CONTEST="Logic & Aptitude"
//
// It refuses to run against anything but a local server.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ptglobal_app/core/config/env.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _email = String.fromEnvironment('E2E_EMAIL');
const _password = String.fromEnvironment('E2E_PASSWORD');
const _contest = String.fromEnvironment('E2E_CONTEST');

/// Lets the test cut the network on demand.
class _Net extends Interceptor {
  bool offline = false;
  @override
  void onRequest(RequestOptions o, RequestInterceptorHandler h) {
    if (offline) {
      h.reject(
        DioException(requestOptions: o, type: DioExceptionType.connectionError),
      );
    } else {
      h.next(o);
    }
  }
}

Finder _label(String s) => find.byWidgetPredicate(
  (w) => w is Text && (w.data ?? '').toLowerCase() == s.toLowerCase(),
  description: 'text "$s"',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('student takes a quiz from sign-in to result', (tester) async {
    expect(
      Uri.parse(Env.apiBase).host,
      anyOf('127.0.0.1', '10.0.2.2'),
      reason: 'never run the end-to-end test against a shared server',
    );
    final net = _Net();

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
          .take(25)
          .join(' | ');
      fail('Timed out waiting for $f. On screen: $seen');
    }

    Future<void> tap(Finder f, {int settle = 700}) async {
      await until(f);
      await tester.ensureVisible(f.first);
      await wait(200);
      await tester.tap(f.first, warnIfMissed: false);
      await wait(settle);
    }

    void step(String s) => debugPrint('E2E > $s');

    // ------------------------------------------------------------ start
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        apiProvider.overrideWith((ref) {
          final dio = Dio(
            BaseOptions(
              baseUrl: Env.apiBase,
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 25),
              headers: {'Accept': 'application/json'},
              validateStatus: (_) => true,
            ),
          )..interceptors.add(net);
          return ApiClient(
            dio: dio,
            readToken: () => ref.read(sessionProvider).token,
            onUnauthorized: () => ref.read(sessionProvider.notifier).expire(),
          );
        }),
      ],
    );
    await container.read(sessionProvider.notifier).restore();
    await container.read(sessionProvider.notifier).clearLocal();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const PtgApp()),
    );

    // ------------------------------------------------------------ sign in
    step('onboarding -> sign in');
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

    step('wrong password is rejected');
    await tester.enterText(find.byType(TextField).at(0), _email);
    await tester.enterText(find.byType(TextField).at(1), 'WrongPass@1');
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(600);
    await tap(_label('Sign in'), settle: 500);
    await until(find.textContaining('do not match'), seconds: 30);
    expect(find.byIcon(Icons.home_rounded), findsNothing);

    step('correct password');
    await tester.tap(find.byType(TextField).at(1));
    await wait(800);
    await tester.enterText(find.byType(TextField).at(1), _password);
    await wait(400);
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(600);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    step(
      'fields before tap: "${fields[0].controller?.text}" '
      'pwLen=${fields[1].controller?.text.length}',
    );
    final button = tester.getRect(_label('Sign in'));
    step(
      'button at $button screen ${tester.view.physicalSize / tester.view.devicePixelRatio}',
    );
    await tap(_label('Sign in'), settle: 2000);
    await until(find.byIcon(Icons.explore_rounded));

    // ------------------------------------------------------------ find
    step('explore + search');
    await tap(find.byIcon(Icons.explore_rounded).last, settle: 2500);
    await until(find.byType(TextField));
    await tester.enterText(find.byType(TextField).first, _contest);
    await wait(2500);
    FocusManager.instance.primaryFocus?.unfocus();
    await wait(500);
    await tap(find.textContaining('$_contest '), settle: 3000);

    // ------------------------------------------------------------ register
    step('register');
    final start = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          RegExp(
            r'^(START|RETAKE|RESUME) ',
            caseSensitive: false,
          ).hasMatch(w.data ?? ''),
      description: 'start button',
    );
    final join = _label('Participate');
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (join.evaluate().isNotEmpty || start.evaluate().isNotEmpty) break;
    }
    if (join.evaluate().isNotEmpty) {
      await tap(join, settle: 3000);
      await tap(_label('Done'), settle: 2500);
    }

    // ------------------------------------------------------------ quiz
    step('start the quiz');
    await tap(start, settle: 1200);
    await tap(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            const ['START', 'RESUME'].contains(w.data?.toUpperCase()),
      ),
      settle: 3000,
    );
    await until(find.byIcon(Icons.grid_view_rounded));

    const right = [
      '32', '2', '10', 'True', // options (mcq / msq / true-false)
    ];
    var offlineDone = false;
    final answered = <String>[];
    for (var n = 0; n < 20; n++) {
      await wait(600);
      // Take the network away for one question in the middle.
      final cut = n == 3 && !offlineDone;
      if (cut) {
        step('network OFF');
        net.offline = true;
      }

      if (find.byType(DropdownButtonFormField<int>).evaluate().isNotEmpty) {
        final drops = find.byType(DropdownButtonFormField<int>);
        final choices = ['Telephone', 'Light bulb', 'Aeroplane'];
        for (var i = 0; i < drops.evaluate().length && i < 3; i++) {
          await tester.ensureVisible(drops.at(i));
          await tester.tap(drops.at(i), warnIfMissed: false);
          await wait(600);
          await tester.tap(find.text(choices[i]).last, warnIfMissed: false);
          await wait(600);
        }
        answered.add('match');
      } else if (find.byType(ReorderableListView).evaluate().isNotEmpty) {
        final handle = find.byIcon(Icons.drag_handle_rounded);
        if (handle.evaluate().length > 1) {
          await tester.timedDrag(
            handle.first,
            const Offset(0, 90),
            const Duration(milliseconds: 600),
          );
          await wait(600);
        }
        expect(find.textContaining('Not answered yet'), findsNothing);
        answered.add('ordering');
      } else if (find.byType(TextField).evaluate().isNotEmpty) {
        final field = tester.widget<TextField>(find.byType(TextField).first);
        final hint = field.decoration?.hintText ?? '';
        final value = hint.startsWith('Blank')
            ? 'New Delhi'
            : hint.startsWith('Your answer')
            ? '60'
            : 'A general rise in prices';
        await tester.enterText(find.byType(TextField).first, value);
        await wait(900);
        FocusManager.instance.primaryFocus?.unfocus();
        answered.add('text:$hint');
      } else {
        var hit = 0;
        for (final r in right) {
          final o = find.text(r);
          if (o.evaluate().isNotEmpty) {
            await tester.ensureVisible(o.first);
            await tester.tap(o.first, warnIfMissed: false);
            await wait(300);
            hit++;
          }
        }
        answered.add('options:$hit');
      }
      await wait(1200);

      if (cut) {
        step('network back');
        expect(
          find.textContaining('retrying'),
          findsOneWidget,
          reason: 'the student must be told the answer is not saved',
        );
        net.offline = false;
        await wait(5000);
        expect(find.text('Saved'), findsOneWidget);
        offlineDone = true;
      }

      if (_label('Review & submit').evaluate().isNotEmpty) break;
      final next = _label('Next').evaluate().isNotEmpty
          ? _label('Next')
          : _label('Skip');
      await tap(next, settle: 500);
    }
    step('answered: $answered');

    step('submit');
    await tap(_label('Review & submit'), settle: 1200);
    await tap(_label('Submit').last, settle: 4000);
    await until(_label('Back to contest'));
    step(
      _label('Level passed!').evaluate().isNotEmpty
          ? 'result: passed'
          : _label('Submitted!').evaluate().isNotEmpty
          ? 'result: submitted (not published)'
          : 'result: not passed',
    );
    await tap(_label('Back to contest'), settle: 3000);

    // ------------------------------------------------------------ sign out
    step('sign out');
    await tap(find.byIcon(Icons.arrow_back_rounded), settle: 1500);
    await tap(find.byIcon(Icons.person_rounded).last, settle: 3000);
    for (var i = 0; i < 5 && _label('Sign out').evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await wait(500);
    }
    await tap(_label('Sign out'), settle: 1500);
    final confirm = _label('Sign out');
    if (confirm.evaluate().length > 1) {
      await tester.tap(confirm.last, warnIfMissed: false);
    }
    await wait(5000);
    expect(container.read(sessionProvider).signedIn, false);
  });
}
