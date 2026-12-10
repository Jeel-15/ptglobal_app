// The admin console's Staff page on the phone: campus choice first (like the
// website), then the members, the profile, and only the allowed buttons.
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
import 'package:ptglobal_app/features/staff/staff/staff_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  _Server({this.campuses = 1});
  final int campuses;
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canDelete = false;
  bool canAdd = false;
  bool canEdit = false;
  bool canAssign = false;
  bool refuse = false;
  Object? lastBody;
  Map<String, dynamic>? saveErrors;

  Map<String, dynamic> row(int id, String name, String role) => {
    'id': id,
    'type': 'school',
    'name': name,
    'email': '${name.split(' ').first.toLowerCase()}@example.test',
    'role': role,
    'designation': role == 'Teacher' ? 'Maths teacher' : null,
    'teaching': '',
    'campus': 'Demo School',
    'active': true,
    'is_owner': role == 'Principal',
    'can': {'edit': false, 'assign': false, 'delete': canDelete},
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    if (o.method == 'POST' || o.method == 'PUT') lastBody = o.data;
    Map<String, dynamic>? errors;
    var status = 200;
    var message = 'ok';
    Object data = <String, dynamic>{};
    switch (o.path) {
      case '/console/staff' when o.method == 'POST':
        if (saveErrors != null) {
          status = 422;
          errors = saveErrors;
        } else {
          status = 201;
          message = 'Staff member added.';
          data = {'id': 20, 'type': 'school'};
        }
      case '/console/staff' when refuse:
        status = 403;
        message = 'You do not have access to this.';
      case '/console/staff':
        final chosen = o.queryParameters['school_id'];
        final search = '${o.queryParameters['search'] ?? ''}'.toLowerCase();
        final rows = chosen == null
            ? <Object>[]
            : [
                if (search.isEmpty || 'meera'.contains(search))
                  row(11, 'Meera Teacher', 'Teacher'),
                if (search.isEmpty) row(12, 'Prakash Principal', 'Principal'),
              ];
        data = {
          'campuses': {
            'schools': [
              {'id': 1, 'name': 'Demo School'},
              if (campuses > 1) {'id': 2, 'name': 'Second School'},
            ],
            'colleges': <Object>[],
          },
          'can': {
            'add': canAdd,
            'edit': false,
            'delete': canDelete,
            'assign': false,
          },
          'staff': rows,
        };
      case '/console/staff/roles':
        data = [
          {
            'id': 5,
            'name': 'Clerk (custom)',
            'teaching': {'kind': null, 'required': false},
          },
          {
            'id': 6,
            'name': 'Teacher',
            'teaching': {'kind': 'school', 'required': true},
          },
        ];
      case '/console/staff/form-schema':
        data = {
          'role_id': 5,
          'fields': [
            {
              'field_key': 'designation',
              'label': 'Designation',
              'field_type': 'text',
              'is_required': true,
              'options': <Object>[],
            },
          ],
          'teaching': {'kind': null, 'required': false},
        };
      case '/console/staff/school/11/permissions':
        if (o.method == 'PUT') {
          message = 'Staff permissions saved.';
        } else {
          data = {
            'user_name': 'Meera Teacher',
            'roles': ['Teacher'],
            'template': ['student.view'],
            'overrides': <String, dynamic>{},
            'effective': ['student.view'],
            'modules': [
              {
                'key': 'student',
                'label': 'Students',
                'group': 'Institutions',
                'permissions': [
                  {'name': 'student.view', 'label': 'View'},
                  {'name': 'student.edit', 'label': 'Edit'},
                ],
              },
            ],
          };
        }
      case '/console/staff/school/11/form':
        data = {
          'id': 11,
          'type': 'school',
          'campus': 'Demo School',
          'campus_id': 1,
          'role_id': 5,
          'name': 'Meera Teacher',
          'email': 'meera@example.test',
          'phone': '9000000011',
          'status': 1,
          'fields': [
            {
              'field_key': 'designation',
              'label': 'Designation',
              'field_type': 'text',
              'is_required': true,
              'options': <Object>[],
            },
          ],
          'field_values': {'designation': 'Maths teacher'},
          'teaching': {'kind': null, 'required': false},
          'teaching_scope': {
            'board': null,
            'medium': null,
            'grades': <Object>[],
          },
        };
      case '/console/staff/school/11':
        if (o.method == 'PUT') {
          message = 'Staff member updated.';
          data = {'id': 11, 'type': 'school'};
        } else if (o.method == 'DELETE') {
          message = 'Staff member deleted.';
        } else {
          data = {
            'id': 11,
            'type': 'school',
            'name': 'Meera Teacher',
            'campus': 'Demo School',
            'email': 'meera@example.test',
            'phone': '9000000011',
            'badges': ['Teacher', 'Active', 'School'],
            'sections': [
              {
                'title': 'Account',
                'rows': [
                  ['Full name', 'Meera Teacher'],
                  ['Mobile', '9000000011'],
                ],
              },
              {
                'title': 'Role',
                'rows': [
                  ['Role', 'Teacher'],
                  ['Designation', 'Maths teacher'],
                ],
              },
            ],
            'can': {'edit': canEdit, 'assign': canAssign, 'delete': canDelete},
          };
        }
      case '/dashboard':
        data = {};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'errors': ?errors,
        'meta': {'last_page': 1, 'total': 2},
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
  }

  Future<void> done(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await _run(t, 600);
  }

  const principal = AuthUser(
    id: 5,
    name: 'Prakash',
    permissions: {'staff.view'},
  );

  test('Staff shows only for a role with staff.view', () {
    expect(modulesFor(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(modulesFor(principal).map((m) => m.id), ['Staff']);
  });

  testWidgets('one campus is chosen for the person and its staff is listed', (
    t,
  ) async {
    server = _Server();
    await show(t, const StaffScreen(), principal);
    expect(find.text('Meera Teacher'), findsOneWidget);
    expect(find.text('Prakash Principal'), findsOneWidget);
    expect(find.text('Owner'), findsOneWidget);
    expect(server.calls.last.$3['school_id'], 1);
    expect(server.calls.last.$3['scope'], 'school');
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('with several campuses the person picks one first', (t) async {
    server = _Server(campuses: 2);
    await show(t, const StaffScreen(), principal);
    expect(find.text('Second School'), findsOneWidget);
    expect(find.text('Meera Teacher'), findsNothing);
    await t.tap(find.text('Second School'));
    await _run(t);
    expect(server.calls.last.$3['school_id'], 2);
    expect(find.text('Meera Teacher'), findsOneWidget);
    await done(t);
  });

  testWidgets('a role that lost access sees why, and no old Add button', (
    t,
  ) async {
    server = _Server()..canAdd = true;
    await show(t, const StaffScreen(), principal);
    expect(find.text('Add staff'), findsOneWidget);
    server.refuse = true; // the role was changed on the website
    await t.drag(find.text('Meera Teacher'), const Offset(0, 400));
    await _run(t);
    expect(find.text('Your access has changed'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Add staff'), findsNothing);
    await done(t);
  });

  testWidgets('search goes to the server', (t) async {
    server = _Server();
    await show(t, const StaffScreen(), principal);
    await t.enterText(find.byType(TextField), 'meera');
    await _run(t, 1000);
    expect(server.calls.last.$3['search'], 'meera');
    expect(find.text('Prakash Principal'), findsNothing);
    await done(t);
  });

  testWidgets(
    'the profile shows sections and hides Delete without permission',
    (t) async {
      server = _Server();
      await show(t, const StaffScreen(), principal);
      await t.tap(find.text('Meera Teacher'));
      await _run(t);
      expect(find.text('Maths teacher'), findsOneWidget);
      expect(find.byTooltip('More'), findsNothing);
      await done(t);
    },
  );

  testWidgets('with staff.delete the person can delete after a confirm', (
    t,
  ) async {
    server = _Server()..canDelete = true;
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Meera Teacher'));
    await _run(t);
    await t.tap(find.byTooltip('More'));
    await _run(t, 400);
    await t.tap(find.text('Delete staff member'));
    await _run(t, 400);
    expect(find.text('Delete this staff member?'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'Delete'));
    await _run(t);
    expect(
      server.calls.any(
        (c) => c.$1 == 'DELETE' && c.$2 == '/console/staff/school/11',
      ),
      isTrue,
    );
    await done(t);
  });
  testWidgets('Add staff: pick a role, fill the form, the server gets it', (
    t,
  ) async {
    server = _Server()..canAdd = true;
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Add staff'));
    await _run(t);
    await t.tap(find.byType(AdmSelect).first);
    await _run(t, 600);
    await t.tap(find.text('Clerk (custom)'));
    await _run(t);
    expect(find.text('Designation'), findsOneWidget);

    final boxes = find.byType(EditableText);
    await t.enterText(boxes.at(0), 'Nita Shah');
    await t.enterText(boxes.at(1), 'nita@example.test');
    await t.enterText(boxes.at(2), '9123456780');
    await t.enterText(boxes.at(3), 'Str0ng!Passw0rd#1');
    await t.enterText(boxes.at(4), 'Clerk');
    await t.tap(find.text('Add staff member'));
    await _run(t);
    final body = server.lastBody! as Map;
    expect(body['role_id'], 5);
    expect(body['school_id'], 1);
    expect(body['scope'], 'school');
    expect((body['fields'] as Map)['designation'], 'Clerk');
    expect(body['phone'], '9123456780');
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('a server error shows under the field', (t) async {
    server = _Server()
      ..canAdd = true
      ..saveErrors = {
        'email': ['The email has already been taken.'],
      };
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Add staff'));
    await _run(t);
    await t.tap(find.byType(AdmSelect).first);
    await _run(t, 600);
    await t.tap(find.text('Clerk (custom)'));
    await _run(t);
    await t.tap(find.text('Add staff member'));
    await _run(t);
    expect(find.text('The email has already been taken.'), findsWidgets);
    await done(t);
  });

  testWidgets('the error calls the field by its label (Mobile, not phone)', (
    t,
  ) async {
    server = _Server()
      ..canAdd = true
      ..saveErrors = {
        'phone': ['The phone field is required.'],
      };
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Add staff'));
    await _run(t);
    await t.tap(find.byType(AdmSelect).first);
    await _run(t, 600);
    await t.tap(find.text('Clerk (custom)'));
    await _run(t);
    await t.tap(find.text('Add staff member'));
    await _run(t);
    expect(find.text('The Mobile field is required.'), findsWidgets);
    expect(find.text('The phone field is required.'), findsNothing);
    await done(t);
  });

  testWidgets('Edit staff starts with the saved values and saves with PUT', (
    t,
  ) async {
    server = _Server()..canEdit = true;
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Meera Teacher'));
    await _run(t);
    await t.tap(find.byTooltip('Edit staff member'));
    await _run(t);
    expect(find.text('Meera Teacher'), findsWidgets);
    expect(find.text('Maths teacher'), findsOneWidget);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(
      server.calls.any(
        (c) => c.$1 == 'PUT' && c.$2 == '/console/staff/school/11',
      ),
      isTrue,
    );
    expect((server.lastBody! as Map)['role_id'], 5);
    await done(t);
  });
  testWidgets('Permissions: switches show the role start, save sends the set', (
    t,
  ) async {
    server = _Server()..canAssign = true;
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Meera Teacher'));
    await _run(t);
    await t.tap(find.text('Permissions'));
    await _run(t);
    expect(find.text('Students'), findsOneWidget);
    await t.tap(find.text('Students'));
    await _run(t, 600);
    expect(find.text('From the role'), findsOneWidget);
    // Nothing changed yet: Save is off.
    await t.tap(find.text('Edit'));
    await _run(t, 400);
    expect(find.text('Added for this person'), findsOneWidget);
    await t.tap(find.text('Save permissions'));
    await _run(t);
    final put = server.calls.lastWhere((c) => c.$1 == 'PUT');
    expect(put.$2, '/console/staff/school/11/permissions');
    expect(((server.lastBody! as Map)['permissions'] as List)..sort(), [
      'student.edit',
      'student.view',
    ]);
    await done(t);
  });

  testWidgets('no Permissions button without staff.assign', (t) async {
    server = _Server();
    await show(t, const StaffScreen(), principal);
    await t.tap(find.text('Meera Teacher'));
    await _run(t);
    expect(find.text('Permissions'), findsNothing);
    await done(t);
  });
}
