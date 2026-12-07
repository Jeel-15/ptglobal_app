// The admin console's Schools / Colleges pages on the phone: the tabs, the details and Edit.
// Add, approve, reject, merge, delete, import and owner access are Super Admin work: they live on
// the website only, so the app never shows them (even if the server still lists them).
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
import 'package:ptglobal_app/features/staff/console_modules.dart';
import 'package:ptglobal_app/features/staff/campuses/campus_detail_screen.dart';
import 'package:ptglobal_app/features/staff/campuses/campus_form_screen.dart';
import 'package:ptglobal_app/features/staff/campuses/campuses_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool admin = true;
  bool duplicates = true;
  Object? lastBody;

  Map<String, dynamic> row(int id, String name, int approval) => {
    'id': id,
    'kind': 'school',
    'name': name,
    'code': 'C$id',
    'city': 'Surat',
    'state': 'Gujarat',
    'source': 'website',
    'approval': approval,
    'active': true,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    const status = 200;
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    switch (o.path) {
      case '/console/campuses/school' when o.method == 'GET':
        final tab = o.queryParameters['tab'];
        data = {
          'kind': 'school',
          'counts': {'all': 2, 'pending': 1, 'approved': 1, 'rejected': 0},
          'sample_url': 'http://x/s.csv',
          'can': {
            'approve': admin,
            'reject': admin,
            'add': admin,
            'import': admin,
          },
          'campuses': [
            if (tab != 'approved') row(7, 'Alpha School', 0),
            if (tab != 'pending') row(8, 'Beta School', 1),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/campuses/school/7' when o.method == 'GET':
        data = {
          'campus': {
            ...row(7, 'Alpha School', 0),
            'address': '12 Main Road',
            'pincode': '395001',
            'email': 'a@school.test',
            'phone': '9000000001',
            'boards': [
              {'name': 'CBSE', 'code': 'CBSE'},
            ],
            'members': 3,
            'students': 40,
            'owner': {
              'name': 'Owner One',
              'email': 'o@x.test',
              'phone': '9000000002',
            },
          },
          'can': {
            'approve': admin,
            'reject': admin,
            'delete': admin,
            'merge': admin,
            'owner_permissions': admin,
            'edit': admin,
          },
        };
      case '/console/campuses/school/7/form':
        data = {
          'contact_name': 'Owner One',
          'contact_email': 'o@x.test',
          'contact_phone': '9000000002',
          'designation': 'Principal',
          'has_owner': true,
          'name': 'Alpha School',
          'udise_code': 'C7',
          'board_id': 3,
          'board_name': 'CBSE',
          'country_id': 1,
          'country_name': 'India',
          'state_id': 2,
          'state_name': 'Gujarat',
          'city_id': 4,
          'city_name': 'Surat',
          'address': '12 Main Road',
          'pincode': '395001',
          'status': 1,
        };
      case '/console/campuses/school/7' when o.method == 'PUT':
        lastBody = o.data;
        message = 'School updated.';
      case '/console/campuses/school/7/merge' when o.method == 'GET':
        data = {
          'matches': [
            if (duplicates)
              {
                'id': 8,
                'name': 'Beta School',
                'code': 'C8',
                'context': '3 student(s) on it',
              },
          ],
        };
      case '/console/campuses/school/7/merge':
        lastBody = o.data;
        message = 'School merged.';
      case '/console/campuses/school/7/owner-permissions':
        data = {
          'user_name': 'Owner One',
          'roles': ['School Admin'],
          'template': ['school.view'],
          'overrides': {},
          'effective': ['school.view'],
          'modules': [
            {
              'key': 'school',
              'label': 'Schools',
              'group': 'Campus',
              'permissions': [
                {'name': 'school.view', 'label': 'View'},
              ],
            },
          ],
        };
      case '/console/campuses/school/7/approve':
      case '/console/campuses/school/7/reject':
        lastBody = o.data;
        message = 'done';
      case '/console/campuses/school/7' when o.method == 'DELETE':
        message = 'School deleted.';
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'meta': meta,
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

  Future<void> show(WidgetTester t, Widget home, AuthUser user) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 900);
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
  }

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  const sa = AuthUser(
    id: 1,
    name: 'Super',
    permissions: {'school.view', 'college.view'},
  );

  test('Schools and Colleges show only for school.view / college.view', () {
    expect(modulesFor(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(modulesFor(sa).map((m) => m.id), ['Schools', 'Colleges']);
    expect(
      modulesFor(
        const AuthUser(id: 2, name: 'P', permissions: {'school.view'}),
      ).map((m) => m.id),
      ['Schools'],
    );
  });

  testWidgets('the list shows the tabs with counts and opens a campus', (
    t,
  ) async {
    server = _Server();
    await show(t, const CampusesScreen(kind: 'school'), sa);
    expect(find.text('Alpha School'), findsOneWidget);
    expect(find.text('Beta School'), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
    await t.tap(find.text('Alpha School'));
    await _run(t);
    expect(find.text('12 Main Road'), findsOneWidget);
    expect(find.text('Owner One'), findsOneWidget);
    await done(t);
  });

  testWidgets('Super Admin buttons are never shown in the app', (t) async {
    server = _Server(); // the server still says Super Admin may do all of it
    await show(t, const CampusesScreen(kind: 'school'), sa);
    expect(find.text('Add school'), findsNothing);
    expect(find.byTooltip('Import CSV'), findsNothing);
    await done(t);
    await show(t, const CampusDetailScreen(kind: 'school', id: 7), sa);
    expect(find.text('Alpha School'), findsWidgets);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    expect(find.text('Owner access'), findsNothing);
    expect(find.byTooltip('More'), findsNothing);
    await done(t);
  });

  testWidgets('Edit shows only when the role may edit', (t) async {
    server = _Server();
    await show(t, const CampusDetailScreen(kind: 'school', id: 7), sa);
    expect(find.byTooltip('Edit school'), findsOneWidget);
    await done(t);
    server = _Server()..admin = false;
    await show(t, const CampusDetailScreen(kind: 'school', id: 7), sa);
    expect(find.byTooltip('Edit school'), findsNothing);
    await done(t);
  });

  testWidgets('the edit form starts with the saved values and saves them', (
    t,
  ) async {
    server = _Server();
    await show(t, const CampusFormScreen(kind: 'school', id: 7), sa);
    expect(find.text('Alpha School'), findsWidgets);
    expect(find.text('CBSE'), findsOneWidget);
    expect(find.text('Surat'), findsOneWidget);
    await t.tap(find.text('Save changes'));
    await _run(t);
    final body = server.lastBody as Map;
    expect(body['name'], 'Alpha School');
    expect(body['contact_email'], 'o@x.test');
    expect(body['board_id'], 3);
    expect(body['city_id'], 4);
    expect(body['status'], 1);
    // The owner already has a login: no password is sent unless typed.
    expect(body.containsKey('password'), isFalse);
    await done(t);
  });
}
