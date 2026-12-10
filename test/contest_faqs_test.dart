// Contest FAQ on the phone: list, search, add several pairs at once, edit, delete.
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
import 'package:ptglobal_app/features/staff/contest_faqs/contest_faqs_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  Object? lastBody;
  bool canEdit = true;
  bool canDelete = true;
  bool canAdd = true;

  Map<String, dynamic> faq(int id, String q, String type) => {
    'id': id,
    'type': type,
    'type_label': type == 'quiz' ? 'Quiz' : 'Essay',
    'question': q,
    'answer': 'Answer to $q',
    'sort_order': id,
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
      case '/console/contest-faqs' when o.method == 'POST':
        lastBody = o.data;
        message = 'FAQs added successfully.';
      case '/console/contest-faqs':
        final q = o.queryParameters['search'];
        data = {
          'total': 2,
          'can': {'add': canAdd, 'edit': canEdit, 'delete': canDelete},
          'types': [
            {'key': 'quiz', 'label': 'Quiz'},
            {'key': 'essay', 'label': 'Essay'},
          ],
          'faqs': [
            if (q == null || 'How long'.contains(q))
              faq(2, 'How long is it?', 'quiz'),
            if (q == null || 'Words'.contains(q)) faq(1, 'Words?', 'essay'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/contest-faqs/2/update':
        lastBody = o.data;
        message = 'FAQ updated successfully.';
      case '/console/contest-faqs/2' when o.method == 'DELETE':
        message = 'FAQ deleted successfully.';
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

  const user = AuthUser(id: 1, name: 'C', permissions: {'contest.view'});

  Finder field(String label, [int i = 0]) => find
      .descendant(
        of: find.widgetWithText(AdmInput, label),
        matching: find.byType(TextField),
      )
      .at(i);

  test('Contest FAQ shows with contest.view, next to Contests', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), contains('Contest FAQ'));
  });

  testWidgets(
    'the list shows the FAQs with their type; search asks the server',
    (t) async {
      server = _Server();
      await show(t, const ContestFaqsScreen(), user);
      expect(find.text('How long is it?'), findsOneWidget);
      expect(find.text('Quiz'), findsOneWidget);
      expect(find.text('Essay'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'Words');
      await _run(t, 1200);
      expect(server.calls.any((c) => c.$3['search'] == 'Words'), isTrue);
      expect(find.text('How long is it?'), findsNothing);
      await done(t);
    },
  );

  testWidgets('Add shows only with the permission', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const ContestFaqsScreen(), user);
    expect(find.byTooltip('Add FAQ'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const ContestFaqsScreen(), user);
    expect(find.byTooltip('Add FAQ'), findsOneWidget);
    await done(t);
  });

  testWidgets('add: checked first, several pairs sent together', (t) async {
    server = _Server();
    await show(t, const ContestFaqsScreen(), user);
    await t.tap(find.byTooltip('Add FAQ'));
    await _run(t, 500);
    await t.tap(find.text('Save FAQ'));
    await _run(t, 300);
    expect(find.text('Please select the contest type.'), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.widgetWithText(AdmSelect, 'Contest type'),
        matching: find.byType(InkWell),
      ),
    );
    await _run(t, 400);
    await t.tap(find.text('Essay').last);
    await _run(t, 400);
    await t.tap(find.text('Save FAQ'));
    await _run(t, 300);
    expect(find.text('Please enter the question.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.enterText(field('Question'), 'One?');
    await t.enterText(field('Answer'), 'Yes');
    await t.ensureVisible(find.text('Add question'));
    await t.tap(find.text('Add question'));
    await _run(t, 300);
    await t.enterText(field('Question', 1), 'Two?');
    await t.enterText(field('Answer', 1), 'No');
    await t.tap(find.text('Save FAQ'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['type'], 'essay');
    final faqs = b['faqs'] as List;
    expect(faqs.length, 2);
    expect(faqs[1], {'question': 'Two?', 'answer': 'No'});
    await done(t);
  });

  testWidgets('edit starts from the saved FAQ; delete asks first', (t) async {
    server = _Server();
    await show(t, const ContestFaqsScreen(), user);
    await t.tap(find.text('How long is it?'));
    await _run(t, 500);
    expect(find.text('Edit FAQ'), findsOneWidget);
    expect(find.text('Add question'), findsNothing);
    await t.enterText(field('Answer'), 'About an hour');
    await t.tap(find.text('Save changes'));
    await _run(t);
    final b = server.lastBody as Map;
    expect(b['type'], 'quiz');
    expect(b['question'], 'How long is it?');
    expect(b['answer'], 'About an hour');
    await done(t);

    server = _Server();
    await show(t, const ContestFaqsScreen(), user);
    await t.tap(find.text('How long is it?'));
    await _run(t, 500);
    await t.ensureVisible(find.text('Delete FAQ'));
    await t.tap(find.text('Delete FAQ'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  testWidgets('a role that may not edit sees the FAQ read-only', (t) async {
    server = _Server()
      ..canEdit = false
      ..canDelete = false;
    await show(t, const ContestFaqsScreen(), user);
    await t.tap(find.text('How long is it?'));
    await _run(t, 500);
    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Delete FAQ'), findsNothing);
    await done(t);
  });
}
