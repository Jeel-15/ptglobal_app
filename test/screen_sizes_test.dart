// The newer screens on the smallest phone with the largest system font.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/app_config.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/auth/forgot_password_screen.dart';
import 'package:ptglobal_app/features/auth/otp_screen.dart';
import 'package:ptglobal_app/features/auth/sign_in_screen.dart';
import 'package:ptglobal_app/features/auth/sign_up_screen.dart';
import 'package:ptglobal_app/features/onboarding/onboarding_screen.dart';
import 'package:ptglobal_app/features/profile/account_screen.dart';
import 'package:ptglobal_app/features/profile/contact_screen.dart';
import 'package:ptglobal_app/features/shell/gate_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'success': true,
      'message': 'ok',
      'data': {
        'features': {
          'social_login': ['google'],
        },
        'social': {'google_client_id': 'x'},
        'support': {
          'contact_subjects': [
            {'key': 'a', 'label': 'Collaboration / Partnership'},
            {'key': 'b', 'label': 'Certificates & results'},
          ],
        },
      },
    }),
    200,
    headers: {
      'content-type': ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() async {
    for (final family in ['Fredoka', 'Nunito']) {
      final loader = FontLoader(family);
      for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
        if (f.path.contains(family)) {
          loader.addFont(
            Future.value(ByteData.sublistView(f.readAsBytesSync())),
          );
        }
      }
      await loader.load();
    }
  });

  final screens = <String, Widget>{
    'welcome': const OnboardingScreen(),
    'sign in': const SignInScreen(),
    'school sign-up': const SignUpScreen(school: true),
    'college sign-up': const SignUpScreen(),
    'code': const OtpScreen(
      login: 'a.very.long.student.name@example-college.ac.in',
      email: 'a.very.long.student.name@example-college.ac.in',
      password: 'x',
    ),
    'forgot password': const ForgotPasswordScreen(),
    'account': const AccountScreen(),
    'contact': const ContactScreen(),
    'finish profile': const FinishProfileScreen(),
    'update': const BlockedScreen(
      AppBlock.update(
        'Please update the app before the exam begins on 16 December.',
        storeUrl: 'https://play.google.com',
      ),
    ),
    'maintenance': const BlockedScreen(
      AppBlock.maintenance('We are back at 5 pm. Your answers are safe.'),
    ),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key} fits 320x640 at 1.6x text', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      final problems = <String>{};
      final old = FlutterError.onError;
      FlutterError.onError = (d) => problems.add(
        '${d.exceptionAsString().split('\n').first} '
        '${RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch('$d')?.group(0) ?? ''}',
      );
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              prefsProvider.overrideWithValue(prefs),
              apiProvider.overrideWithValue(
                ApiClient(
                  readToken: () => null,
                  dio: Dio(
                    BaseOptions(
                      baseUrl: 'http://x/api/v1',
                      validateStatus: (_) => true,
                    ),
                  )..httpClientAdapter = _Server(),
                ),
              ),
            ],
            child: MaterialApp(
              theme: buildPtgTheme(),
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c).copyWith(
                  textScaler: const TextScaler.linear(1.6),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: entry.value,
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        for (var i = 0; i < 6; i++) {
          final list = find.byType(Scrollable);
          if (list.evaluate().isEmpty) break;
          await tester.drag(
            list.first,
            const Offset(0, -450),
            warnIfMissed: false,
          );
          await tester.pump(const Duration(milliseconds: 200));
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 50));
      } finally {
        FlutterError.onError = old;
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
