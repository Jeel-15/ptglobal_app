// Quiz levels on the phone: tabs, search, add / edit with the website's checks, delete and import.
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
import 'package:ptglobal_app/features/staff/quiz_levels/quiz_levels_screen.dart';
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

  Map<String, dynamic> level(int id, String name, int status) => {
    'id': id,
    'name': name,
    'code': 'L$id',
    'sequence': id,
    'pass_percent': 40.0,
    'certificate': 'Merit',
    'top_n': null,
    'top_n_scope': null,
    'top_n_label': '—',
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
      case '/console/quiz-levels' when o.method == 'POST':
        lastBody = o.data;
        message = 'Quiz level added successfully.';
      case '/console/quiz-levels':
        final st = o.queryParameters['status'];
        data = {
          'counts': {'all': 2, '1': 1, '0': 1},
          'can': {
            'add': canAdd,
            'edit': canEdit,
            'delete': canDelete,
            'import': canImport,
          },
          'certificates': [
            {'key': 'Participation', 'label': 'Participation'},
            {'key': 'Merit', 'label': 'Merit'},
          ],
          'top_n_scopes': [
            {'key': 'category', 'label': 'Category-wise'},
          ],
          'sample_url': 'http://x/s.csv',
          'levels': [
            if (st != '0') level(1, 'Junior', 1),
            if (st != '1') level(2, 'Senior', 0),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/quiz-levels/1/update':
        lastBody = o.data;
        message = 'Quiz level updated successfully.';
      case '/console/quiz-levels/1' when o.method == 'DELETE':
        message = 'Quiz level deleted successfully.';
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

  const user = AuthUser(id: 1, name: 'Q', permissions: {'quiz_level.view'});

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  test('Quiz levels show only for quiz_level.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Quiz levels']);
  });

  testWidgets('the list shows tabs with counts; a tab asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const QuizLevelsScreen(), user);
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
    await show(t, const QuizLevelsScreen(), user);
    expect(find.byTooltip('Add quiz level'), findsNothing);
    expect(find.byTooltip('Import CSV'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const QuizLevelsScreen(), user);
    expect(find.byTooltip('Add quiz level'), findsOneWidget);
    expect(find.byTooltip('Import CSV'), findsOneWidget);
    await done(t);
  });

  testWidgets('add: checked first, then sent as the website wants', (t) async {
    server = _Server();
    await show(t, const QuizLevelsScreen(), user);
    await t.tap(find.byTooltip('Add quiz level'));
    await _run(t, 500);
    await t.tap(find.text('Save quiz level'));
    await _run(t, 300);
    expect(find.text('Please enter the level name.'), findsOneWidget);
    await t.enterText(field('Level name'), 'Beginner');
    await t.enterText(field('Code'), 'beg');
    await t.enterText(field('Sequence'), '3');
    await t.enterText(field('Pass %'), '150');
    await t.tap(find.text('Save quiz level'));
    await _run(t, 300);
    expect(find.text('Pass % must be 0 to 100.'), findsOneWidget);
    await t.enterText(field('Pass %'), '45.5');
    await t.tap(find.text('Save quiz level'));
    await _run(t, 300);
    expect(find.text('Please select the certificate type.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Certificate'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 400);
    await t.tap(find.text('Merit').last);
    await _run(t, 400);
    await t.enterText(field('Pass %'), '45.5');
    await t.tap(find.text('Save quiz level'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['code'], 'BEG');
    expect(b['sequence'], 3);
    expect(b['pass_percent'], 45.5);
    expect(b['certificate'], 'Merit');
    expect(b['status'], 1);
    expect(b['top_n'], isNull);
    await done(t);
  });

  testWidgets('edit starts from the saved level; delete asks first', (t) async {
    server = _Server();
    await show(t, const QuizLevelsScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 500);
    expect(find.text('Edit quiz level'), findsOneWidget);
    await t.enterText(field('Pass %'), '50');
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect((server.lastBody as Map)['pass_percent'], 50.0);
    expect((server.lastBody as Map)['code'], 'L1');
    await done(t);

    server = _Server();
    await show(t, const QuizLevelsScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete quiz level'));
    await t.tap(find.text('Delete quiz level'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('a role that may not edit sees the level read-only', (t) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false;
    await show(t, const QuizLevelsScreen(), user);
    await t.tap(find.text('Junior'));
    await _run(t, 500);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete quiz level'), findsNothing);
    await done(t);
  });
}
