// Contest categories on the phone: tabs, add / edit with the website's checks (grades for school, degree levels for college), delete.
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
import 'package:ptglobal_app/features/staff/contest_categories/contest_categories_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canEdit = true;
  bool canDelete = true;
  bool canImport = true;
  bool canAdd = true;

  Map<String, dynamic> cat(int id, String name, int status, String aud) => {
    'id': id,
    'name': name,
    'code': 'C$id',
    'audience': aud,
    'audience_label': aud == 'school' ? 'School' : 'College',
    'grades_label': aud == 'school' ? 'Class 6, Class 7' : null,
    'levels_label': aud == 'college' ? 'UG' : null,
    'sequence': id,
    'source': 'manual',
    'status': status,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path, o.queryParameters));
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    switch (o.path) {
      case '/console/contest-categories' when o.method == 'POST':
        lastBody = o.data;
        message = 'Contest category added successfully.';
      case '/console/contest-categories/options':
        data = {
          'audiences': [
            {'key': 'school', 'label': 'School'},
            {'key': 'college', 'label': 'College'},
            {'key': 'both', 'label': 'Both'},
          ],
          'grades': [
            {'id': 6, 'label': 'Class 6'},
            {'id': 7, 'label': 'Class 7'},
          ],
          'degree_levels': [
            {
              'id': 20,
              'label': 'UG',
              'member_ids': [20, 21],
            },
            {
              'id': 30,
              'label': 'PG',
              'member_ids': [30],
            },
          ],
        };
      case '/console/contest-categories/1' when o.method == 'GET':
        data = {
          'category': {
            ...cat(1, 'Junior', 1, 'school'),
            'grade_ids': [6, 7],
            'degree_level_ids': <int>[],
          },
        };
      case '/console/contest-categories/2':
        data = {
          'category': {
            ...cat(2, 'Senior', 0, 'college'),
            'grade_ids': <int>[],
            'degree_level_ids': [21],
          },
        };
      case '/console/contest-categories':
        final st = o.queryParameters['status'];
        data = {
          'counts': {'all': 2, '1': 1, '0': 1},
          'can': {
            'add': canAdd,
            'edit': canEdit,
            'delete': canDelete,
            'import': canImport,
          },
          'sample_url': 'http://x/s.csv',
          'categories': [
            if (st != '0') cat(1, 'Junior', 1, 'school'),
            if (st != '1') cat(2, 'Senior', 0, 'college'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/contest-categories/1/update':
      case '/console/contest-categories/2/update':
        lastBody = o.data;
        message = 'Contest category updated successfully.';
      case '/console/contest-categories/1' when o.method == 'DELETE':
        message = 'Contest category deleted successfully.';
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': message,
        'data': data,
        'meta': meta,
      }),
      200,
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
    name: 'C',
    permissions: {'contest_category.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  Finder select(String label) => find.descendant(
    of: find.widgetWithText(AdmSelect, label),
    matching: find.byType(InkWell),
  );

  test('Contest categories show only for contest_category.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Contest categories']);
  });

  testWidgets('the list shows tabs with counts; a tab asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestCategoriesScreen(), user);
    expect(find.text('Junior'), findsOneWidget);
    expect(find.text('Senior'), findsOneWidget);
    await t.tap(find.text('Inactive').first);
    await _run(t);
    expect(server.calls.any((c) => c.$3['status'] == '0'), isTrue);
    expect(find.text('Junior'), findsNothing);
    await done(t);
  });

  testWidgets('Add, Import show only with their permission', (t) async {
    server = _Server()
      ..canAdd = false
      ..canImport = false;
    await show(t, const ContestCategoriesScreen(), user);
    expect(find.byTooltip('Add contest category'), findsNothing);
    expect(find.byTooltip('Import CSV'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const ContestCategoriesScreen(), user);
    expect(find.byTooltip('Add contest category'), findsOneWidget);
    expect(find.byTooltip('Import CSV'), findsOneWidget);
    await done(t);
  });

  testWidgets(
    'add: grades for school, checked first, sent as the website wants',
    (t) async {
      server = _Server();
      await show(t, const ContestCategoriesScreen(), user);
      await t.tap(find.byTooltip('Add contest category'));
      await _run(t, 500);
      await t.tap(find.text('Save contest category'));
      await _run(t, 300);
      expect(find.text('Please enter category name.'), findsOneWidget);
      await t.enterText(field('Category name'), 'Beginner');
      await t.enterText(field('Code'), 'beg');
      await t.tap(find.text('Save contest category'));
      await _run(t, 300);
      expect(find.text('Please select audience.'), findsOneWidget);
      await t.tap(select('Audience'));
      await _run(t, 400);
      await t.tap(find.text('School').last);
      await _run(t, 400);
      // School shows Grades, not Degree levels.
      expect(find.text('Degree levels'), findsNothing);
      await t.enterText(field('Sequence'), '5');
      await t.tap(find.text('Save contest category'));
      await _run(t, 300);
      expect(
        find.text('Please select at least one grade from Grade master.'),
        findsOneWidget,
      );
      expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
      await t.tap(select('Grades'));
      await _run(t, 400);
      await t.tap(find.text('Class 7'));
      await _run(t, 200);
      await t.tap(find.text('Done'));
      await _run(t, 400);
      await t.tap(find.text('Save contest category'));
      await _run(t);
      final b = server.lastBody as Map;
      expect(b['code'], 'BEG');
      expect(b['audience'], 'school');
      expect(b['grade_ids'], [7]);
      expect(b['degree_level_ids'], isEmpty);
      expect(b['sequence'], 5);
      expect(b['status'], 1);
      await done(t);
    },
  );

  testWidgets('edit starts from what was saved; delete asks first', (t) async {
    server = _Server();
    await show(t, const ContestCategoriesScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 600);
    expect(find.text('Edit contest category'), findsOneWidget);
    expect(find.text('Class 6, Class 7'), findsWidgets);
    await t.enterText(field('Category name'), 'Junior B');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['name'], 'Junior B');
    expect(b['code'], 'C1');
    expect(b['grade_ids'], [6, 7]);
    await done(t);

    server = _Server();
    await show(t, const ContestCategoriesScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 600);
    await t.ensureVisible(find.text('Delete contest category'));
    await t.tap(find.text('Delete contest category'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('a college category: the saved university row shows as UG once', (
    t,
  ) async {
    server = _Server();
    await show(t, const ContestCategoriesScreen(), user);
    await t.tap(find.text('Senior'));
    await _run(t, 600);
    expect(find.text('Grades'), findsNothing);
    await t.tap(find.text('Save changes'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['degree_level_ids'], [20]);
    expect(b['grade_ids'], isEmpty);
    await done(t);
  });

  testWidgets('a role that may not edit sees the category read-only', (
    t,
  ) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false;
    await show(t, const ContestCategoriesScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 600);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete contest category'), findsNothing);
    await done(t);
  });
}
