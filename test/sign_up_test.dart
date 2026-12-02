// In-app sign-up (school and college), Google sign-in and the contact form,
// against a fake server, on a small phone with large text.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/network/api_exception.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/auth/data/social_sign_in.dart';
import 'package:ptglobal_app/features/auth/sign_in_screen.dart';
import 'package:ptglobal_app/features/auth/sign_up_screen.dart';
import 'package:ptglobal_app/features/profile/contact_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final posts = <(String, Map<String, dynamic>)>[];
  final queries = <String, Map<String, dynamic>>{};
  bool accountExists = false;
  bool google = true;
  Map<String, dynamic>? registerErrors;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    var status = 200;
    Map<String, dynamic> data = {};
    Map<String, dynamic>? errors;
    if (o.method == 'POST') {
      posts.add((o.path, Map<String, dynamic>.from(o.data as Map)));
    }
    if (o.path.startsWith('/masters/')) {
      final name = o.path.split('/').last;
      queries[name] = Map<String, dynamic>.from(o.queryParameters);
      data = {
        'results': [
          {'id': 7, 'text': 'Listed $name'},
        ],
      };
    }
    if (o.path == '/app/config') {
      data = {
        'features': {
          'social_login': google ? ['google'] : <String>[],
          'sign_up': true,
        },
        'social': {'google_client_id': google ? 'web-client' : null},
        'support': {
          'contact_subjects': [
            {'key': 'support', 'label': 'Support'},
            {'key': 'contest', 'label': 'Contest'},
          ],
        },
      };
    }
    if (o.path == '/auth/social/google') {
      data = accountExists
          ? {
              'registered': true,
              'token': 'tok',
              'user': {'id': 5, 'name': 'Asha'},
            }
          : {
              'registered': false,
              'name': 'Asha Patel',
              'email': 'asha@gmail.com',
            };
    }
    if (o.path == '/auth/register') {
      if (registerErrors != null) {
        status = 422;
        errors = registerErrors;
      } else if ((o.data as Map)['social_token'] != null) {
        data = {
          'token': 'tok',
          'user': {'id': 6, 'name': 'Asha'},
        };
      } else {
        data = {'otp_required': true};
      }
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status == 200,
        'message': status == 200 ? 'ok' : 'Invalid',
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

Future<void> _run(WidgetTester tester, [int ms = 1000]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Server server;
  late ProviderContainer container;
  var googleToken = 'id-token';
  ApiException? googleError;

  setUp(() {
    server = _Server();
    googleToken = 'id-token';
    googleError = null;
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> show(WidgetTester tester, Widget home) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        googleTokenProvider.overrideWithValue((_) async {
          if (googleError != null) throw googleError!;
          return googleToken;
        }),
        apiProvider.overrideWithValue(
          ApiClient(
            readToken: () => null,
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
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildPtgTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: const TextScaler.linear(1.3),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await _run(tester, 2000);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await _run(tester, 4000);
  }

  Future<void> tapOn(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await _run(tester, 300);
    await tester.tap(f);
    await _run(tester, 900);
  }

  Future<void> type(WidgetTester tester, String label, String value) async {
    final f = find.widgetWithText(TextField, label);
    await tester.ensureVisible(f);
    await tester.enterText(f, value);
    await _run(tester, 200);
  }

  Future<void> pick(WidgetTester tester, String key, String path) async {
    await tapOn(tester, find.byKey(ValueKey('pick_$key')));
    await tester.tap(find.text('Listed $path'));
    await _run(tester, 900);
  }

  const place = ['country:countries', 'state:states', 'city:cities'];
  const school = [
    'board:boards',
    'school:schools',
    'medium:mediums',
    'grade:grades',
  ];
  const college = [
    'university:universities',
    'college:colleges',
    'degree_level:degree-levels',
    'degree:degrees',
    'major:majors',
    'semester:semesters',
  ];

  Future<void> fill(
    WidgetTester tester,
    List<String> campus, {
    bool password = true,
  }) async {
    await type(tester, 'Mobile number', '9876543210');
    if (password) {
      await type(tester, 'Password', 'Str0ng@Pass');
      await type(tester, 'Password again', 'Str0ng@Pass');
    }
    for (final item in [...place, ...campus]) {
      final [key, path] = item.split(':');
      await pick(tester, key, path);
    }
    await tapOn(tester, find.text('I accept the Terms and Privacy Policy'));
    await tapOn(tester, find.text('CREATE ACCOUNT'));
  }

  testWidgets('empty form: nothing is sent, fields are marked', (tester) async {
    await show(tester, const SignUpScreen(school: true));
    await tapOn(tester, find.text('CREATE ACCOUNT'));
    expect(server.posts, isEmpty);
    expect(find.text('Please fill the highlighted fields.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  for (final (name, isSchool, campus) in const [
    ('school', true, school),
    ('college', false, college),
  ]) {
    testWidgets('$name sign-up sends the website fields, then asks the code', (
      tester,
    ) async {
      await show(tester, SignUpScreen(school: isSchool));
      await type(tester, 'Full name', 'Asha Patel');
      await type(tester, 'Email', 'Asha@Example.com');
      await fill(tester, campus);

      final body = server.posts.single.$2;
      expect(server.posts.single.$1, '/auth/register');
      expect(body['email'], 'asha@example.com');
      expect(body['whatsapp'], '9876543210');
      expect(body['student_track'], name);
      expect(body['terms'], true);
      for (final item in [...place, ...campus]) {
        expect(body['${item.split(':').first}_id'], 7);
      }
      // Each list is filtered by the choice above it.
      expect(server.queries['states'], {'country_id': 7});
      if (!isSchool) {
        expect(server.queries['colleges'], {'university_id': 7});
        expect(server.queries['semesters'], {'major_id': 7});
      }
      expect(find.text('Check your email'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }

  /// Picks "not in the list" by typing [text].
  Future<void> typeOther(WidgetTester tester, String key, String text) async {
    await tapOn(tester, find.byKey(ValueKey('pick_$key')));
    await tester.enterText(find.byType(TextField).last, text);
    await _run(tester, 600);
    await tester.tap(find.textContaining('not in the list'));
    await _run(tester, 900);
  }

  testWidgets('typed school board: the lists below use the common ones', (
    tester,
  ) async {
    await show(tester, const SignUpScreen(school: true));
    for (final item in place) {
      final [key, path] = item.split(':');
      await pick(tester, key, path);
    }
    await typeOther(tester, 'board', 'My Own Board');
    await pick(tester, 'medium', 'mediums');
    expect(server.queries['mediums'], {'common': 1, 'country_id': 7});
    await pick(tester, 'grade', 'grades');
    expect(server.queries['grades'], {
      'common': 1,
      'country_id': 7,
      'medium_id': 7,
    });
    await close(tester);
  });

  testWidgets('typed college and degree: semester is still offered', (
    tester,
  ) async {
    await show(tester, const SignUpScreen());
    for (final item in place) {
      final [key, path] = item.split(':');
      await pick(tester, key, path);
    }
    await typeOther(tester, 'university', 'My University');
    await typeOther(tester, 'college', 'My College');
    await pick(tester, 'degree_level', 'degree-levels');
    expect(server.queries['degree-levels'], {'common': 1, 'country_id': 7});
    await pick(tester, 'degree', 'degrees');
    expect(server.queries['degrees'], {'degree_level_id': 7, 'common': 1});
    await typeOther(tester, 'major', 'My Major');
    await pick(tester, 'semester', 'semesters');
    expect(server.queries['semesters'], {'degree_id': 7});
    await close(tester);
  });

  testWidgets('server errors are shown on the form', (tester) async {
    server.registerErrors = {
      'mobile': ['The mobile has already been taken.'],
    };
    await show(tester, const SignUpScreen(school: true));
    await type(tester, 'Full name', 'Asha');
    await type(tester, 'Email', 'a@b.com');
    await fill(tester, school);
    expect(find.text('The mobile has already been taken.'), findsWidgets);
    await close(tester);
  });

  testWidgets('Google, existing account: signed in', (tester) async {
    server.accountExists = true;
    await show(tester, const SignInScreen());
    await tapOn(tester, find.text('CONTINUE WITH GOOGLE'));
    await _run(tester, 3000);
    expect(server.posts.single.$2['token'], 'id-token');
    expect(container.read(sessionProvider).signedIn, true);
    await close(tester);
  });

  testWidgets('Google, new person: sign-up without password or code', (
    tester,
  ) async {
    await show(tester, const SignInScreen(track: 0));
    await tapOn(tester, find.text('CONTINUE WITH GOOGLE'));
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    expect(container.read(sessionProvider).signedIn, false);

    await fill(tester, school, password: false);
    final body = server.posts.last.$2;
    expect(body['social_provider'], 'google');
    expect(body['social_token'], 'id-token');
    expect(body['email'], 'asha@gmail.com');
    expect(body.containsKey('password'), false);
    expect(container.read(sessionProvider).signedIn, true);
    await close(tester);
  });

  test('a "canceled" that is really Google refusing the app is told apart', () {
    expect(isGoogleRefusal('[16] Account reauth failed.'), true);
    expect(isGoogleRefusal('28444: Developer console is not set up'), true);
    expect(isGoogleRefusal('activity is cancelled by the user.'), false);
    expect(isGoogleRefusal(null), false);
  });

  testWidgets('a Google failure is written on the screen', (tester) async {
    googleError = ApiException(
      kind: ApiErrorKind.unknown,
      message: 'Google sign-in is not set up for this app yet.',
    );
    await show(tester, const SignInScreen());
    await tapOn(tester, find.text('CONTINUE WITH GOOGLE'));
    expect(find.textContaining('not set up'), findsOneWidget);
    expect(server.posts, isEmpty);
    await close(tester);
  });

  testWidgets('sign-up page also offers Google, and fills the form from it', (
    tester,
  ) async {
    await show(tester, const SignUpScreen(school: true));
    await tapOn(tester, find.text('CONTINUE WITH GOOGLE'));
    expect(find.text('Asha Patel'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    expect(find.text('CONTINUE WITH GOOGLE'), findsNothing);

    await fill(tester, school, password: false);
    expect(server.posts.last.$2['social_token'], 'id-token');
    expect(server.posts.last.$2['email'], 'asha@gmail.com');
    expect(container.read(sessionProvider).signedIn, true);
    await close(tester);
  });

  testWidgets('no Google button when the server has it off', (tester) async {
    server.google = false;
    await show(tester, const SignInScreen());
    expect(find.text('CONTINUE WITH GOOGLE'), findsNothing);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('contact form sends to the website inbox', (tester) async {
    await show(tester, const ContactScreen());
    await tapOn(tester, find.text('SEND MESSAGE'));
    expect(find.text('Please fill every field.'), findsOneWidget);
    expect(server.posts, isEmpty);

    await type(tester, 'First name', 'Asha');
    await type(tester, 'Last name', 'Patel');
    await type(tester, 'Email', 'asha@example.com');
    await type(tester, 'Phone', '9876543210');
    await tapOn(tester, find.text('Contest'));
    await type(tester, 'Message', 'I need help.');
    await tapOn(tester, find.text('SEND MESSAGE'));
    expect(server.posts.single.$1, '/contact');
    expect(server.posts.single.$2['subject'], 'contest');
    expect(find.textContaining('Thanks!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
