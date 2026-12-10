// The admin console's Assessment types page on the phone: the list, the website's rules before a
// save, the update route and the buttons that follow the permission.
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
import 'package:ptglobal_app/features/staff/assessment_types/assessment_type_form_screen.dart';
import 'package:ptglobal_app/features/staff/assessment_types/assessment_types_data.dart';
import 'package:ptglobal_app/features/staff/assessment_types/assessment_types_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canEdit = true;
  Object? lastBody;
  int? failStatus;
  String failMessage = 'Check the form.';

  Map<String, dynamic> type() => {
    'id': 4,
    'name': 'Chapter Test',
    'code': 'chapter',
    'max_chapters': 1,
    'max_sequence': 3,
    'sort_order': 1,
    'status': 1,
    'assessments': 2,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var status = 200;
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    Map<String, dynamic>? errors;
    if (o.path == '/console/assessment-types' && o.method == 'GET') {
      data = {
        'total': 1,
        'can': {'add': canEdit, 'edit': canEdit, 'delete': canEdit},
        'types': [type()],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (o.method != 'GET') {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        message = failMessage;
        errors = {
          'code': ['The code has already been taken.'],
        };
      } else {
        message = o.method == 'DELETE' ? 'Assessment type deleted.' : 'Saved.';
      }
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': status < 400,
        'message': message,
        'data': data,
        'meta': meta,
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

  const user = AuthUser(
    id: 1,
    name: 'Editor',
    permissions: {'assessment_type.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Assessment types show only for assessment_type.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Assessment types']);
  });

  testWidgets('the list shows the cap, numbering and use count', (t) async {
    server = _Server();
    await show(t, const AssessmentTypesScreen(), user);
    expect(find.text('Chapter Test'), findsOneWidget);
    expect(find.text('Up to 1 chapters'), findsOneWidget);
    expect(find.text('Tests 1–3'), findsOneWidget);
    expect(find.text('2 assessments'), findsOneWidget);
    await done(t);
  });

  testWidgets('add shows only with assessment_type.add', (t) async {
    server = _Server()..canEdit = false;
    await show(t, const AssessmentTypesScreen(), user);
    expect(find.byTooltip('Add assessment type'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const AssessmentTypesScreen(), user);
    expect(find.byTooltip('Add assessment type'), findsOneWidget);
    await done(t);
  });

  testWidgets('the website\'s rules are checked before the server is asked', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const AssessmentTypeFormScreen(can: TypeCan(add: true)),
      user,
    );
    await t.tap(find.text('Save assessment type'));
    await _run(t, 400);
    expect(find.text('Please enter the name.'), findsOneWidget);
    await t.enterText(field('Name'), 'Quiz');
    await t.enterText(field('Code'), 'quiz');
    await t.enterText(field('Chapter cap (empty = no cap)'), '99');
    await t.tap(find.text('Save assessment type'));
    await _run(t, 400);
    expect(
      find.text('Chapter cap must be from 1 to 50, or empty for no cap.'),
      findsOneWidget,
    );
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets('a valid type is sent as the website expects', (t) async {
    server = _Server();
    await show(
      t,
      const AssessmentTypeFormScreen(can: TypeCan(add: true)),
      user,
    );
    await t.enterText(field('Name'), 'Quiz');
    await t.enterText(field('Code'), 'quiz');
    await t.enterText(field('Highest test number (empty = not numbered)'), '3');
    await t.tap(find.text('Save assessment type'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(server.calls.last.$2, '/console/assessment-types');
    expect(b['name'], 'Quiz');
    expect(b['max_chapters'], '');
    expect(b['max_sequence'], '3');
    expect(b['status'], 1);
    await done(t);
  });

  testWidgets(
    'editing posts to the update route; the server\'s message shows',
    (t) async {
      server = _Server()..failStatus = 422;
      await show(
        t,
        AssessmentTypeFormScreen(
          type: _Server().type(),
          can: const TypeCan(edit: true),
        ),
        user,
      );
      await t.enterText(field('Code'), 'dup');
      await _run(t, 300);
      await t.tap(find.text('Save changes'));
      await _run(t);
      expect(server.calls.last.$2, '/console/assessment-types/4/update');
      expect(find.text('The code has already been taken.'), findsWidgets);
      await done(t);
    },
  );

  testWidgets('delete asks first and shows why the server refuses', (t) async {
    server = _Server()
      ..failStatus = 422
      ..failMessage =
          'Cannot delete this type because assessments are using it.';
    await show(
      t,
      AssessmentTypeFormScreen(
        type: _Server().type(),
        can: const TypeCan(edit: true, delete: true),
      ),
      user,
    );
    await t.ensureVisible(find.text('Delete assessment type'));
    await t.tap(find.text('Delete assessment type'));
    await _run(t, 400);
    expect(find.text('Delete this assessment type?'), findsOneWidget);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(
      find.text('Cannot delete this type because assessments are using it.'),
      findsOneWidget,
    );
    await done(t);
  });

  testWidgets('read-only without edit', (t) async {
    server = _Server();
    await show(
      t,
      AssessmentTypeFormScreen(type: _Server().type(), can: const TypeCan()),
      user,
    );
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete assessment type'), findsNothing);
    await done(t);
  });
}
