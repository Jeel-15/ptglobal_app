// The Question bank on the phone: list, filters, one question, analytics and delete.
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
import 'package:ptglobal_app/features/staff/question_bank/question_bank_screen.dart';
import 'package:ptglobal_app/features/staff/question_bank/question_detail_screen.dart';
import 'package:ptglobal_app/features/staff/question_bank/question_form_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canImport = true;
  bool canDelete = true;
  Object? lastBody;

  Map<String, dynamic> row(int id, String code, String status) => {
    'id': id,
    'code': code,
    'text': 'What is $code?',
    'type': 'mcq',
    'type_label': 'MCQ',
    'track': 'school',
    'track_label': 'School',
    'level': 'Class 5',
    'scope': 'Maths · Numbers',
    'marks': 2.0,
    'source': 'manual',
    'status': status,
    'status_label': status == 'draft' ? 'Draft' : 'Published',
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
      case '/console/question-bank' when o.method == 'POST':
        lastBody = o.data;
        message = 'Question added successfully.';
      case '/console/question-bank':
        final st = o.queryParameters['publish_status'];
        data = {
          'counts': {
            'all': 2,
            'draft': 1,
            'review': 0,
            'approved': 0,
            'published': 1,
          },
          'can': {
            'add': false,
            'edit': false,
            'delete': canDelete,
            'import': canImport,
          },
          'sample_url': 'http://x/s.csv',
          'questions': [
            if (st != 'published') row(1, 'QA1', 'draft'),
            if (st != 'draft') row(2, 'QB2', 'published'),
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 2};
      case '/console/question-bank/options':
        data = {
          'types': [
            {'key': 'mcq', 'label': 'MCQ'},
            {'key': 'essay', 'label': 'Essay'},
          ],
          'statuses': [
            {'key': 'draft', 'label': 'Draft'},
            {'key': 'published', 'label': 'Published'},
          ],
          'audiences': [
            {'key': 'both', 'label': 'Both'},
          ],
          'difficulty_scores': [],
          'cognitive_skills': [],
          'modes': {
            'mcq': 'options',
            'msq': 'options',
            'numeric': 'numeric',
            'essay': 'text',
          },
          'languages': [
            {'code': 'HI', 'name': 'Hindi'},
          ],
          'max_translations': 20,
          'tracks': [
            {'key': 'school', 'label': 'School'},
            {'key': 'college', 'label': 'College'},
          ],
        };
      case '/console/question-bank/1' when o.method == 'GET':
        data = {
          'question': {
            'id': 1,
            'code': 'QA1',
            'title': null,
            'statement': '<p>What is two plus two?</p>',
            'type': 'mcq',
            'marks': 2,
            'negative_marks': 0,
            'publish_status': 'draft',
            'academic_track': 'school',
            'audience': 'both',
            'board_id': 3,
            'subject_id': 5,
            'entry_source': 'csv',
            'options': [
              {'option_text': 'Three', 'is_correct': false},
              {'option_text': 'Four', 'is_correct': true},
            ],
            'translations': [],
          },
          'names': {'subject': 'Maths', 'grade': 'Class 5', 'board': 'CBSE'},
          'type_label': 'MCQ',
          'status_label': 'Draft',
          'track_label': 'School',
          'can': {'delete': canDelete, 'edit': true},
        };
      case '/masters/boards':
        data = {
          'results': [
            {'id': 3, 'text': 'CBSE'},
          ],
        };
      case '/masters/subjects':
        data = {
          'results': [
            {'id': 5, 'text': 'Maths'},
          ],
        };
      case '/console/question-bank/1/update':
        lastBody = o.data;
        message = 'Question updated successfully.';
      case '/console/question-bank/1/analytics':
        data = {
          'data': {
            'responses': 12,
            'correct_answer_rate': '75%',
            'skip_rate': '0%',
            'avg_time': '8s',
            'facility_index': '0.75',
            'discrimination_index': 'Not enough answers yet',
            'top_wrong': 'Three',
            'review': false,
          },
        };
      case '/console/question-bank/1' when o.method == 'DELETE':
        message = 'Question deleted.';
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

  const user = AuthUser(id: 1, name: 'Q', permissions: {'question.view'});

  test('the Question bank shows only for question.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Question bank']);
  });

  testWidgets('the list shows tabs with counts; a tab asks the server', (
    t,
  ) async {
    server = _Server();
    await show(t, const QuestionBankScreen(), user);
    expect(find.text('What is QA1?'), findsOneWidget);
    expect(find.text('What is QB2?'), findsOneWidget);
    await t.tap(find.text('Draft').first);
    await _run(t);
    expect(server.calls.any((c) => c.$3['publish_status'] == 'draft'), isTrue);
    expect(find.text('What is QB2?'), findsNothing);
    await done(t);
  });

  testWidgets('Import CSV shows only for a role that may import', (t) async {
    server = _Server();
    await show(t, const QuestionBankScreen(), user);
    expect(find.byTooltip('Import CSV'), findsOneWidget);
    await done(t);
    server = _Server()..canImport = false;
    await show(t, const QuestionBankScreen(), user);
    expect(find.byTooltip('Import CSV'), findsNothing);
    await done(t);
  });

  testWidgets('a question opens with its answer and shows analytics on tap', (
    t,
  ) async {
    server = _Server();
    await show(t, const QuestionDetailScreen(id: 1), user);
    expect(find.text('What is two plus two?'), findsOneWidget);
    expect(find.text('Four'), findsOneWidget);
    expect(find.text('Correct answer'), findsOneWidget);
    expect(find.text('CSV import'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Show analytics'), 300);
    await t.tap(find.text('Show analytics'));
    await _run(t);
    expect(find.text('75%'), findsOneWidget);
    await done(t);
  });

  testWidgets('Delete shows only with the permission and asks first', (
    t,
  ) async {
    server = _Server()..canDelete = false;
    await show(t, const QuestionDetailScreen(id: 1), user);
    await t.scrollUntilVisible(find.text('Show analytics'), 300);
    expect(find.text('Delete question'), findsNothing);
    await done(t);

    server = _Server();
    await show(t, const QuestionDetailScreen(id: 1), user);
    await t.scrollUntilVisible(find.text('Delete question'), 300);
    await t.ensureVisible(find.text('Delete question'));
    await _run(t, 200);
    await t.tap(find.text('Delete question'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await t.tap(find.text('Delete').last);
    await _run(t);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isTrue);
    await done(t);
  });

  Future<void> pick(WidgetTester t, String label, String option) async {
    final box = find.widgetWithText(AdmSelect, label);
    await t.ensureVisible(box);
    await t.tap(find.descendant(of: box, matching: find.byType(InkWell)));
    await _run(t, 500);
    await t.tap(find.text(option).last);
    await _run(t, 500);
  }

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  Map<String, String> sent(Object? body) => {
    for (final f in (body as FormData).fields) f.key: f.value,
  };

  testWidgets('add: an MCQ is checked, then sent with the website\'s fields', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const QuestionFormScreen(),
      const AuthUser(
        id: 1,
        name: 'Q',
        permissions: {'question.view', 'question.add'},
      ),
    );
    // Nothing chosen: stopped before the server.
    await t.tap(find.text('Save question'));
    await _run(t, 300);
    expect(find.text('Choose the question type.'), findsOneWidget);
    await pick(t, 'Question type', 'MCQ');
    await t.enterText(field('Question'), 'What is 2 + 2?');
    await t.tap(find.text('Save question'));
    await _run(t, 300);
    expect(find.text('Choose the board and the subject.'), findsOneWidget);
    await pick(t, 'Board', 'CBSE');
    await pick(t, 'Subject', 'Maths');
    // Classification is on by default: it needs a difficulty band.
    await t.ensureVisible(find.text('Classify this question'));
    await t.tap(find.text('Classify this question'));
    await _run(t, 300);
    await t.enterText(field('Option 1'), 'Three');
    await t.enterText(field('Option 2'), 'Four');
    await t.tap(find.text('Save question'));
    await _run(t, 300);
    expect(find.text('Tick exactly one correct option.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await t.ensureVisible(find.byType(Checkbox).at(1));
    await t.tap(find.byType(Checkbox).at(1));
    await _run(t, 200);
    await t.tap(find.text('Save question'));
    await _run(t);
    final f = sent(server.lastBody);
    expect(f['type'], 'mcq');
    expect(f['board_id'], '3');
    expect(f['subject_id'], '5');
    expect(f['use_question_classification'], '0');
    expect(f['statement'], contains('What is 2 + 2?'));
    expect(f['marks'], '1');
    final opts = jsonDecode(f['options']!) as List;
    expect(opts.map((o) => (o as Map)['is_correct']), [false, true]);
    await done(t);
  });

  testWidgets(
    'edit starts from the saved question and keeps the statement as it was',
    (t) async {
      server = _Server();
      await show(
        t,
        const QuestionFormScreen(id: 1),
        const AuthUser(
          id: 1,
          name: 'Q',
          permissions: {'question.view', 'question.edit'},
        ),
      );
      expect(find.text('What is two plus two?'), findsOneWidget);
      expect(find.text('Three'), findsOneWidget);
      expect(find.text('CBSE'), findsOneWidget);
      await t.enterText(field('Marks'), '5');
      await _run(t, 200);
      await t.tap(find.text('Save changes'));
      await _run(t);
      final f = sent(server.lastBody);
      // The rich text was not edited: it goes back exactly as saved.
      expect(f['statement'], '<p>What is two plus two?</p>');
      expect(f['marks'], '5');
      expect(f['board_id'], '3');
      final opts = jsonDecode(f['options']!) as List;
      expect(opts.map((o) => (o as Map)['option_text']), ['Three', 'Four']);
      await done(t);
    },
  );

  testWidgets('Add and Edit buttons follow the permission', (t) async {
    server = _Server();
    await show(
      t,
      const QuestionBankScreen(),
      const AuthUser(id: 1, name: 'Q', permissions: {'question.view'}),
    );
    expect(find.byTooltip('Add question'), findsNothing);
    await done(t);
  });
}
