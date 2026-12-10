// The admin console's Campus roles page on the phone: roles of one campus, the
// role's page with only the allowed buttons, add, permissions and form fields.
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
import 'package:ptglobal_app/features/staff/roles/roles_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canAdd = false;
  bool canEdit = false;
  bool canAssign = false;
  bool canDelete = false;
  Object? lastBody;

  Map<String, dynamic> role(int id, String name, {bool system = false}) => {
    'id': id,
    'name': name,
    'description': 'Handles the front desk',
    'scope': 'school',
    'campus': 'Demo School',
    'parent': 'School Admin',
    'is_system': system,
    'active': true,
    'permissions_count': 3,
    'can': {'edit': canEdit, 'assign': canAssign, 'delete': canDelete},
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    if (o.method == 'POST' || o.method == 'PUT') lastBody = o.data;
    var status = 200;
    var message = 'ok';
    Object data = <String, dynamic>{};
    switch (o.path) {
      case '/console/campus-roles' when o.method == 'POST':
        status = 201;
        message = 'Campus role created.';
        data = {'id': 40};
      case '/console/campus-roles':
        data = {
          'campuses': {
            'schools': [
              {'id': 1, 'name': 'Demo School'},
            ],
            'colleges': <Object>[],
          },
          'can': {'add': canAdd},
          'roles': [role(31, 'Clerk'), role(32, 'Principal', system: true)],
        };
      case '/console/campus-roles/parents':
        data = [
          {'id': 9, 'name': 'School Admin (system)'},
        ];
      case '/console/campus-roles/31':
        if (o.method == 'DELETE') {
          message = 'Campus role deleted.';
        } else {
          data = role(31, 'Clerk')
            ..['school_id'] = 1
            ..['parent_id'] = 9
            ..['fields_count'] = 1;
        }
      case '/console/campus-roles/31/permissions':
        if (o.method == 'PUT') {
          message = 'Permissions saved.';
        } else {
          data = {
            'id': 31,
            'name': 'Clerk',
            'selected': ['student.view', 'contest.view'],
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
      case '/console/campus-roles/31/fields':
        if (o.method == 'PUT') {
          message = 'Form fields saved.';
        } else {
          data = {
            'role_id': 31,
            'role_name': 'Clerk',
            'can_edit': canEdit,
            'fields': [
              {
                'id': 1,
                'field_key': 'employee_code',
                'label': 'Employee code',
                'field_type': 'text',
                'options': <Object>[],
                'is_required': true,
                'maps_to': 'member.employee_code',
              },
            ],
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

  const user = AuthUser(
    id: 5,
    name: 'Prakash',
    permissions: {'campus_role.view'},
  );

  test('Campus roles shows only for a role with campus_role.view', () {
    expect(modulesFor(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(modulesFor(user).map((m) => m.id), ['Campus roles']);
  });

  testWidgets('the only campus is chosen and its roles are listed', (t) async {
    server = _Server();
    await show(t, const RolesScreen(), user);
    expect(find.text('Clerk'), findsOneWidget);
    expect(find.text('Principal'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(server.calls.last.$3['school_id'], 1);
    expect(server.calls.last.$3['scope'], 'school');
    expect(find.text('Add role'), findsNothing);
    expect(t.takeException(), isNull);
    await done(t);
  });

  testWidgets('the role page hides every button without permission', (t) async {
    server = _Server();
    await show(t, const RolesScreen(), user);
    await t.tap(find.text('Clerk'));
    await _run(t);
    expect(find.text('Handles the front desk'), findsOneWidget);
    expect(find.text('Permissions'), findsWidgets);
    expect(find.byTooltip('Edit role'), findsNothing);
    expect(find.byTooltip('More'), findsNothing);
    // The fields can be read, but there is no way to change them.
    await t.tap(find.text('Form fields'));
    await _run(t);
    expect(find.text('Employee code'), findsOneWidget);
    expect(find.text('Save fields'), findsNothing);
    expect(find.text('Add field'), findsNothing);
    await done(t);
  });

  testWidgets(
    'with campus_role.delete the role can be deleted after a confirm',
    (t) async {
      server = _Server()..canDelete = true;
      await show(t, const RolesScreen(), user);
      await t.tap(find.text('Clerk'));
      await _run(t);
      await t.tap(find.byTooltip('More'));
      await _run(t, 400);
      await t.tap(find.text('Delete role'));
      await _run(t, 400);
      expect(find.text('Delete this role?'), findsOneWidget);
      await t.tap(find.widgetWithText(TextButton, 'Delete'));
      await _run(t);
      expect(
        server.calls.any(
          (c) => c.$1 == 'DELETE' && c.$2 == '/console/campus-roles/31',
        ),
        isTrue,
      );
      await done(t);
    },
  );

  testWidgets('Add role sends the name, campus and scope', (t) async {
    server = _Server()..canAdd = true;
    await show(t, const RolesScreen(), user);
    await t.tap(find.text('Add role'));
    await _run(t);
    await t.enterText(find.byType(TextField).first, 'Librarian');
    await t.tap(find.text('Add role').last);
    await _run(t);
    final body = server.lastBody as Map;
    expect(body['name'], 'Librarian');
    expect(body['scope'], 'school');
    expect(body['school_id'], 1);
    expect(body['status'], true);
    await done(t);
  });

  testWidgets('Add role asks for a name first', (t) async {
    server = _Server()..canAdd = true;
    await show(t, const RolesScreen(), user);
    await t.tap(find.text('Add role'));
    await _run(t);
    await t.tap(find.text('Add role').last);
    await _run(t, 400);
    expect(find.text('Please enter the role name.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets('permissions: switch one on, save sends only the offered ones', (
    t,
  ) async {
    server = _Server()..canAssign = true;
    await show(t, const RolesScreen(), user);
    await t.tap(find.text('Clerk'));
    await _run(t);
    await t.tap(find.text('Permissions').first);
    await _run(t);
    expect(find.text('Save permissions'), findsOneWidget);
    await t.tap(find.text('Students'));
    await _run(t, 400);
    await t.tap(find.text('Edit'));
    await _run(t, 400);
    await t.tap(find.text('Save permissions'));
    await _run(t);
    final body = server.lastBody as Map;
    // contest.view is on for the role but not offered: it is not sent.
    expect(body['permissions'], ['student.edit', 'student.view']);
    await done(t);
  });

  testWidgets('form fields: add one and save', (t) async {
    server = _Server()..canEdit = true;
    await show(t, const RolesScreen(), user);
    await t.tap(find.text('Clerk'));
    await _run(t);
    await t.tap(find.text('Form fields').first);
    await _run(t);
    expect(find.text('Employee code'), findsOneWidget);
    await t.tap(find.text('Add field'));
    await _run(t, 600);
    await t.enterText(find.byType(TextField).first, 'Blood group');
    await t.tap(find.text('Done'));
    await _run(t, 600);
    await t.tap(find.text('Save fields'));
    await _run(t);
    final fields = ((server.lastBody as Map)['fields'] as List)
        .cast<Map<String, dynamic>>();
    expect(fields.length, 2);
    expect(fields[0]['id'], 1);
    expect(fields[1]['field_key'], 'blood_group');
    expect(fields[1]['label'], 'Blood group');
    expect(fields[1]['sort_order'], 2);
    await done(t);
  });
}
