// Force update / maintenance, the unfinished-profile gate, account & security,
// and fixing a mistyped email on the code screen.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:ptglobal_app/features/auth/otp_screen.dart';
import 'package:ptglobal_app/features/profile/account_screen.dart';
import 'package:ptglobal_app/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  Map<String, dynamic> app = {};
  final calls = <(String, String, Object?)>[];
  int deleteStatus = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.data));
    var status = 200;
    Map<String, dynamic> data = {};
    Map<String, dynamic>? errors;
    if (o.path == '/app/config') data = {'app': app};
    if (o.path == '/auth/account') {
      status = deleteStatus;
      if (status != 200) {
        errors = {
          'password': ['Password is incorrect.'],
        };
      }
    }
    if (o.path == '/auth/otp/update-email') {
      data = {'email': 'right@example.com'};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status == 200,
        'message': status == 200 ? 'ok' : 'Password is incorrect.',
        'data': data,
        'errors': ?errors,
      }),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _run(WidgetTester tester, [int ms = 2000]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Server server;
  late ProviderContainer container;

  setUp(() {
    server = _Server();
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    bool incomplete = false,
    bool signedIn = true,
    Size size = const Size(320, 640),
    double scale = 1.4,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        appVersionProvider.overrideWith((_) async => '1.0.0'),
        apiProvider.overrideWithValue(
          ApiClient(
            readToken: () => 't',
            dio: Dio(
              BaseOptions(
                baseUrl: 'http://x/api/v1',
                validateStatus: (_) => true,
              ),
            )..httpClientAdapter = server,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (signedIn) {
      await container
          .read(sessionProvider.notifier)
          .signIn(
            AuthResult(
              't',
              AuthUser(
                id: 1,
                name: 'Asha',
                isStudent: true,
                needsOnboarding: incomplete,
              ),
            ),
          );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildPtgTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await _run(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await _run(tester, 3000);
  }

  test('versions are compared by number, and rubbish never blocks', () {
    expect(AppBlock.isOlder('1.0.0', '1.0.1'), true);
    expect(AppBlock.isOlder('1.9.0', '1.10.0'), true);
    expect(AppBlock.isOlder('2.0.0', '1.10.0'), false);
    expect(AppBlock.isOlder('1.0.0+7', '1.0.0'), false);
    expect(AppBlock.isOlder('1.0.0', 'soon'), false);
    expect(AppBlock.from({}, '1.0.0'), isNull);
  });

  testWidgets('an old version is told to update', (tester) async {
    server.app = {
      'android': {'min_version': '2.0.0', 'store_url': 'https://play.example'},
      'force_update_message': 'Please update before the exam.',
    };
    await show(tester, const AppGate());
    expect(find.text('Please update before the exam.'), findsOneWidget);
    expect(find.text('UPDATE NOW'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('maintenance blocks, and Try again lets the student in', (
    tester,
  ) async {
    server.app = {
      'maintenance': {'enabled': true, 'message': 'Back at 5 pm.'},
    };
    await show(tester, const AppGate(), signedIn: false);
    expect(find.text('Back at 5 pm.'), findsOneWidget);

    server.app = {};
    await tester.tap(find.text('TRY AGAIN'));
    await _run(tester);
    expect(find.text('Back at 5 pm.'), findsNothing);
    await close(tester);
  });

  testWidgets('unfinished profile stops before the app, with a way out', (
    tester,
  ) async {
    await show(tester, const AppGate(), incomplete: true);
    expect(find.text('One last step'), findsOneWidget);
    expect(find.byIcon(Icons.explore_rounded), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await _run(tester);
    expect(container.read(sessionProvider).signedIn, false);
    await close(tester);
  });

  testWidgets('password change is checked, then sent', (tester) async {
    await show(
      tester,
      const AccountScreen(),
      size: const Size(360, 1600),
      scale: 1,
    );
    Future<void> submit(String a, String b, String c) async {
      for (final (label, value) in [
        ('Current password', a),
        ('New password', b),
        ('New password again', c),
      ]) {
        final field = find.widgetWithText(TextField, label);
        await tester.enterText(field, value);
        await _run(tester, 200);
      }
      await tester.tap(find.text('CHANGE PASSWORD'));
      await _run(tester, 800);
    }

    await submit('old-pass-1', 'short', 'short');
    expect(find.textContaining('at least 8'), findsOneWidget);
    await submit('old-pass-1', 'new-pass-123', 'new-pass-124');
    expect(find.textContaining('do not match'), findsOneWidget);
    expect(server.calls, isEmpty);

    await submit('old-pass-1', 'new-pass-123', 'new-pass-123');
    expect(server.calls.single.$2, '/auth/change-password');
    expect((server.calls.single.$3! as Map)['current_password'], 'old-pass-1');
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('delete needs the right password', (tester) async {
    server.deleteStatus = 422;
    await show(tester, const AccountScreen());
    await tester.scrollUntilVisible(
      find.text('DELETE MY ACCOUNT'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _run(tester, 400);
    await tester.tap(find.text('DELETE MY ACCOUNT'));
    await _run(tester, 800);
    expect(server.calls, isEmpty, reason: 'asking comes first');

    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.text('Delete forever'));
    await _run(tester, 800);
    expect(find.text('Password is incorrect.'), findsOneWidget);
    expect(container.read(sessionProvider).signedIn, true);

    server.deleteStatus = 200;
    await tester.enterText(find.byType(TextField).last, 'right-pass');
    await tester.tap(find.text('Delete forever'));
    await _run(tester);
    expect(server.calls.last.$1, 'DELETE');
    expect((server.calls.last.$3! as Map)['password'], 'right-pass');
    expect(container.read(sessionProvider).signedIn, false);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a mistyped email can be fixed on the code screen', (
    tester,
  ) async {
    await show(
      tester,
      const OtpScreen(
        login: 'typo@example.com',
        email: 'typo@example.com',
        password: 'secret-123',
      ),
      signedIn: false,
    );
    await tester.tap(find.text('Wrong email? Change it'));
    await _run(tester, 800);
    await tester.enterText(find.byType(TextField).last, 'right@example.com');
    await tester.tap(find.text('Send code'));
    await _run(tester, 1000);

    expect(server.calls.last.$3, {
      'login': 'typo@example.com',
      'password': 'secret-123',
      'email': 'right@example.com',
    });
    expect(find.textContaining('right@example.com'), findsOneWidget);
    await close(tester);
  });
}
