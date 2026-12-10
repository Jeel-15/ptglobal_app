// School and college staff: their own app (not the student one), Home,
// profile, and sharing a story. Parents get a kind notice.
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
import 'package:ptglobal_app/core/session/auth_models.dart';
import 'package:ptglobal_app/features/shell/app_shell.dart';
import 'package:ptglobal_app/features/staff/edit_staff_profile_screen.dart';
import 'package:ptglobal_app/features/staff/staff_data.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Object?)>[];
  Map<String, dynamic> gradesQuery = {};
  String change = '+50%';
  int submitStatus = 201;
  Map<String, dynamic>? submitErrors;

  static const profile = {
    'user': {
      'id': 5,
      'name': 'Meera Teacher',
      'email': 'meera@example.test',
      'phone': '9000000011',
      'is_student': false,
      'is_educator': true,
    },
    'role_label': 'Teacher',
    'status_label': 'Active',
    'member_since': '01 Dec 2026',
    'campuses': [
      {
        'type': 'school',
        'name': 'Demo School',
        'role': 'Teacher',
        'designation': 'Teacher',
        'department': 'Mathematics',
      },
    ],
    'teaching_scope': {
      'kind': 'school',
      'grade_labels': ['Class 6', 'Class 7'],
    },
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.data));
    var status = 200;
    var ok = true;
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic>? errors;
    switch (o.path) {
      case '/staff/profile':
        data = o.method == 'PUT'
            ? {
                ...profile,
                'user': {
                  ...(profile['user']! as Map<String, dynamic>),
                  'name': 'Meera Patel',
                },
              }
            : profile;
      case '/masters/mediums':
        data = {
          'results': [
            {'id': 3, 'text': 'English'},
            {'id': 4, 'text': 'Gujarati'},
          ],
        };
      case '/masters/grades':
        gradesQuery = o.queryParameters;
        data = {
          'results': [
            {'id': 21, 'text': 'Class 6'},
            {'id': 22, 'text': 'Class 7'},
            {'id': 23, 'text': 'Class 8'},
          ],
        };
      case '/staff/profile/teaching-scope':
        data = profile;
      case '/staff/dashboard':
        data = {
          'scope_title': 'Teacher overview · Demo School',
          'scope_note': 'your students’ contest activity.',
          'date_label': 'Wednesday, 02 Dec 2026',
          'cards': [
            {
              'label': 'Registrations',
              'value': 3,
              'tone': 'cream',
              'change': change,
              'change_label': 'today vs yesterday',
              'down': false,
            },
          ],
          'lists': [
            {
              'key': 'registrations',
              'label': 'Registrations',
              'heads': ['Student', 'Campus', 'Contest', 'Status', 'Time'],
              'rows': [
                [
                  'Asha Patel',
                  'Demo School',
                  'Quiz Fest',
                  'Confirmed',
                  '10:30',
                ],
              ],
              'total': 1,
              'alert': false,
              'empty': 'Nothing Registrations today.',
            },
          ],
          'insights': {
            'pipeline': {
              'title': 'Campus pipeline',
              'subtitle': 'Today’s funnel',
              'labels': ['Registrations', 'Attempts'],
              'values': [4, 2],
            },
            'radial': {
              'title': 'Cert share',
              'subtitle': 'Certificates ÷ attempts today',
              'values': [25],
              'label': 'Issued',
            },
            'donut': {
              'title': 'Today’s mix',
              'subtitle': 'Queue totals',
              'labels': ['Registrations'],
              'values': [1],
            },
            'bars': {
              'title': 'Registrations · 14 days',
              'subtitle': 'Campus scope',
              'labels': ['01 Dec', '02 Dec'],
              'values': [0, 3],
            },
          },
        };
      case '/dashboard':
        data = {
          'certificates': [
            {
              'uuid': 'c1',
              'title': 'Participation',
              'contest': 'Quiz Fest',
              'issued_at': '2 Dec 2026',
            },
          ],
        };
      case '/blog/submit':
        status = submitStatus;
        if (status >= 400) {
          ok = false;
          message =
              'Only teachers, principals and other educators can share a story.';
          errors = submitErrors;
        } else {
          message =
              'Thanks! Your story was submitted and is now awaiting review by our team.';
        }
      case '/events/e1':
        data = {
          'uuid': 'e1',
          'title': 'Science Meet',
          'starts_at': '2027-01-05T10:00:00+05:30',
          'fee_label': 'Free',
          'status': 'open',
          'can_register': true,
        };
      case '/events':
        data = {'events': <Object>[]};
      case '/app/config':
        data = {'app': <String, dynamic>{}};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': ok,
        'message': message,
        'data': data,
        'errors': ?errors,
        'meta': {'last_page': 1},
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

Future<void> _run(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late _Server server;

  setUp(() {
    server = _Server();
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<ProviderContainer> show(
    WidgetTester t,
    Widget home,
    AuthUser user,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 780);
    addTearDown(t.view.reset);
    final container = ProviderContainer(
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
    await container
        .read(sessionProvider.notifier)
        .signIn(AuthResult('t', user));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAdminTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await _run(t);
    return container;
  }

  const teacher = AuthUser(id: 5, name: 'Meera Teacher', isEducator: true);

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  testWidgets('a teacher gets the staff app with the admin pages only', (
    t,
  ) async {
    await show(t, const AppGate(), teacher);
    expect(find.textContaining(', Meera'), findsOneWidget); // greeting
    expect(find.text('Demo School'), findsOneWidget);
    // Only what the website's admin console has: Dashboard and Profile. None of
    // the website's student pages (Explore, Stories, contests, certificates).
    expect(
      find.widgetWithText(NavigationDestination, 'Dashboard'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(NavigationDestination, 'Profile'),
      findsOneWidget,
    );
    for (final website in [
      'Explore',
      'Stories',
      'My contests',
      'Certificates',
    ]) {
      expect(find.bySemanticsLabel(website), findsNothing);
    }
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('a role without a dashboard is told, not shown empty cards', (
    t,
  ) async {
    await show(t, const AppGate(), const AuthUser(id: 6, name: 'Office Staff'));
    expect(find.textContaining('Your role has no dashboard'), findsOneWidget);
    expect(server.calls.any((c) => c.$2 == '/staff/dashboard'), isFalse);
    await done(t);
  });

  testWidgets('a parent is told it is coming, with a way out', (t) async {
    await show(
      t,
      const AppGate(),
      const AuthUser(id: 7, name: 'Parent', isParent: true),
    );
    expect(find.text('Parent access is coming soon'), findsOneWidget);
    expect(find.text('SIGN OUT'), findsOneWidget);
    await done(t);
  });

  testWidgets('profile tab shows details, teaching classes and the campus', (
    t,
  ) async {
    await show(t, const AppGate(), teacher);
    await t.tap(find.widgetWithText(NavigationDestination, 'Profile'));
    await _run(t);
    expect(find.text('meera@example.test'), findsOneWidget);
    expect(find.text('Class 6', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('Mathematics'), findsWidgets);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('editing sends name and phone only', (t) async {
    final c = await show(
      t,
      EditStaffProfileScreen(profile: StaffProfile.fromJson(_Server.profile)),
      teacher,
    );
    await t.enterText(find.byType(TextField).first, 'Meera Patel');
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await _run(t);
    final put = server.calls.firstWhere((x) => x.$1 == 'PUT');
    expect(put.$3, {'name': 'Meera Patel', 'phone': '9000000011'});
    expect(c.read(sessionProvider).user?.name, 'Meera Patel');
    await done(t);
  });

  testWidgets('a teacher changes the classes taught, as on the website', (
    t,
  ) async {
    final j = {
      ..._Server.profile,
      'teaching_scope': {
        'kind': 'school',
        'can_edit': true,
        'grades_required': true,
        'board_id': 1,
        'medium_id': 3,
        'medium_name': 'English',
        'grade_ids': [21, 22],
        'grade_labels': ['6', '7'],
      },
    };
    await show(
      t,
      EditStaffProfileScreen(profile: StaffProfile.fromJson(j)),
      teacher,
    );
    expect(find.text('Teaching classes'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Class 6, Class 7'), findsOneWidget);
    // The classes follow the medium: pick the classes again.
    await t.tap(find.text('Class 6, Class 7'));
    await _run(t);
    await t.tap(find.text('Class 8'));
    await t.tap(find.text('Class 6'));
    await t.tap(find.text('Done'));
    await _run(t);
    expect(find.text('Class 7, Class 8'), findsOneWidget);
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await _run(t);
    final puts = server.calls.where((x) => x.$1 == 'PUT').toList();
    // The public class list needs the board the teacher works under.
    expect(server.gradesQuery['board_id'], 1);
    expect(server.gradesQuery['medium_id'], 3);
    // Name and phone were not touched: only the teaching scope is sent.
    expect(puts.map((x) => x.$2), ['/staff/profile/teaching-scope']);
    expect(puts.single.$3, {
      'medium_id': 3,
      'grade_ids': [22, 23],
    });
    await done(t);
  });

  testWidgets('a role that does not teach sees no teaching block', (t) async {
    await show(
      t,
      EditStaffProfileScreen(profile: StaffProfile.fromJson(_Server.profile)),
      teacher,
    );
    expect(find.text('Teaching classes'), findsNothing);
    await done(t);
  });

  testWidgets('a figure that did not change shows a flat arrow, not a climb', (
    t,
  ) async {
    const meera = AuthUser(
      id: 5,
      name: 'Meera Teacher',
      isEducator: true,
      permissions: {'dashboard.view'},
    );
    server.change = '0%';
    await show(t, const AppGate(), meera);
    expect(find.byIcon(Icons.trending_flat_rounded), findsOneWidget);
    expect(find.byIcon(Icons.trending_up_rounded), findsNothing);
    await done(t);
    server.change = '+50%';
    await show(t, const AppGate(), meera);
    expect(find.byIcon(Icons.trending_up_rounded), findsOneWidget);
    await done(t);
  });

  testWidgets('the dashboard shows only for a role that has it', (t) async {
    await show(
      t,
      const AppGate(),
      const AuthUser(
        id: 5,
        name: 'Meera Teacher',
        isEducator: true,
        permissions: {'dashboard.view'},
      ),
    );
    expect(find.text('Teacher overview · Demo School'), findsOneWidget);
    expect(find.text('Registrations'), findsWidgets);
    expect(find.text('Asha Patel', skipOffstage: false), findsOneWidget);
    // The website's Insights block: the four charts, as numbers.
    for (final title in [
      'Insights',
      'Campus pipeline',
      'Cert share',
      'Today’s mix',
      'Registrations · 14 days',
    ]) {
      expect(find.text(title, skipOffstage: false), findsOneWidget);
    }
    expect(find.text('25%', skipOffstage: false), findsOneWidget);
    expect(find.text('Most in a day: 3', skipOffstage: false), findsOneWidget);
    expect(server.calls.any((c) => c.$2 == '/staff/dashboard'), isTrue);
    await done(t);

    // No permission: the dashboard is not even asked for.
    server.calls.clear();
    await show(t, const AppGate(), teacher);
    expect(server.calls.any((c) => c.$2 == '/staff/dashboard'), isFalse);
    expect(find.text('Teacher overview · Demo School'), findsNothing);
    await done(t);
  });
}
