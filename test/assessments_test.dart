// The admin console's Assessments pages on the phone: the list and filters, the form, Manage
// (publish, chapters, questions, marks, reading materials) and the buttons that follow the permission.
// The admin console's Assessments pages on the phone: the list and filters, the form, Manage
// (publish, chapters, questions, marks, reading materials) and the buttons that follow the permission.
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
import 'package:ptglobal_app/features/staff/assessments/assessment_bank_screen.dart';
import 'package:ptglobal_app/features/staff/assessments/assessment_form_screen.dart';
import 'package:ptglobal_app/features/staff/assessments/assessment_manage_screen.dart';
import 'package:ptglobal_app/features/staff/assessments/assessment_questions_screen.dart';
import 'package:ptglobal_app/features/staff/assessments/assessments_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_widgets.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String, Map<String, dynamic>)>[];
  bool canAdd = true;
  bool canEdit = true;
  bool canDelete = true;
  bool published = false;
  Object? lastBody;
  int? failStatus;
  String failMessage = 'Check the form.';

  Map<String, dynamic> row() => {
    'id': 5,
    'title': 'Numbers test',
    'code': 'NUM-1',
    'type': 'Chapter Test',
    'sequence_no': 2,
    'academic': 'CBSE · Class 5 · Maths',
    'chapters': 1,
    'questions': 2,
    'status': published ? 'published' : 'draft',
    'published': published,
  };

  Map<String, dynamic> full() => {
    ...row(),
    'assessment_type_id': 1,
    'board_id': 3,
    'board_name': 'CBSE',
    'grade_id': 4,
    'grade_name': 'Class 5',
    'subject_id': 6,
    'subject_name': 'Maths',
    'medium_id': null,
    'medium_name': null,
    'book_id': null,
    'book_title': null,
    'certificate_template_id': null,
    'duration_minutes': 30,
    'pass_percentage': 40.0,
    'scoring_strategy': 'best',
    'instructions': 'Read well.',
    'chapter_ids': [11],
    'summary': {'questions': 2, 'chapters': 1, 'total_marks': 7},
  };

  AssessmentCanMap can() => {
    'add': canAdd,
    'edit': canEdit,
    'delete': canDelete,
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
    final p = o.path;
    final get = o.method == 'GET';
    if (p == '/console/assessments' && get) {
      final st = o.queryParameters['status'];
      data = {
        'counts': {'all': 2, 'published': 1, 'draft': 1},
        'can': can(),
        'types': [
          {'id': 1, 'name': 'Chapter Test'},
          {'id': 2, 'name': 'Monthly Test'},
        ],
        'assessments': [if (st != 'published' || published) row()],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (p == '/console/assessments/options') {
      data = {
        'types': [
          {
            'id': 1,
            'name': 'Chapter Test',
            'code': 'chapter',
            'max_chapters': 1,
            'max_sequence': 3,
          },
          {
            'id': 2,
            'name': 'Monthly Test',
            'code': 'monthly',
            'max_chapters': null,
            'max_sequence': null,
          },
        ],
        'strategies': [
          {'key': 'best', 'label': 'Best attempt'},
          {'key': 'latest', 'label': 'Latest attempt'},
        ],
        'default_strategy': 'best',
        'books': [
          {'id': 8, 'title': 'Maths Guide'},
        ],
        'certificate_templates': [
          {'id': 9, 'name': 'Classic', 'code': 'CL'},
        ],
      };
    } else if (p.startsWith('/masters/') && get) {
      final name = p.split('/').last;
      data = {
        'results': [
          if (name == 'boards') {'id': 3, 'text': 'CBSE'},
          if (name == 'grades') {'id': 4, 'text': 'Class 5'},
          if (name == 'subjects') {'id': 6, 'text': 'Maths'},
          if (name == 'mediums') {'id': 7, 'text': 'English'},
        ],
      };
    } else if (p == '/console/assessments/5' && get) {
      data = {'assessment': full(), 'can': can()};
    } else if (p == '/console/assessments/5/manage') {
      data = {
        'assessment': full(),
        'can': can(),
        'chapters': [
          {'id': 11, 'name': 'Numbers'},
          {'id': 12, 'name': 'Fractions'},
        ],
        'materials': [
          {
            'id': 1,
            'title': 'Notes',
            'kind': 'Link',
            'meta': 'https://x.test/n',
            'url': 'https://x.test/n',
          },
        ],
      };
    } else if (p == '/console/assessments/5/questions' && get) {
      data = {
        'can': can(),
        'questions': [
          {
            'question_id': 21,
            'order': 1,
            'code': 'Q1',
            'text': 'What is 2 + 2?',
            'chapter': 'Numbers',
            'type': 'MCQ',
            'default_marks': 2.0,
            'marks_override': null,
            'marks': 2.0,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 1};
    } else if (p == '/console/assessments/5/bank' && get) {
      data = {
        'questions': [
          {
            'id': 31,
            'code': 'B1',
            'text': 'Name a prime',
            'chapter': 'Numbers',
            'type': 'MCQ',
            'marks': 1.0,
          },
          {
            'id': 32,
            'code': 'B2',
            'text': 'Name an even',
            'chapter': 'Numbers',
            'type': 'MCQ',
            'marks': 1.0,
          },
        ],
      };
      meta = {'current_page': 1, 'last_page': 1, 'total': 2};
    } else if (!get) {
      lastBody = o.data;
      if (failStatus != null) {
        status = failStatus!;
        message = failMessage;
        errors = {
          'title': ['The title field is required.'],
        };
      } else {
        message = switch (o.method) {
          'DELETE' => 'Removed.',
          _ => 'Saved.',
        };
        if (p == '/console/assessments') data = {'id': 9};
        if (p.endsWith('/publish')) published = true;
        if (p.endsWith('/unpublish')) published = false;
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

typedef AssessmentCanMap = Map<String, bool>;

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
    permissions: {'assessment.view'},
  );

  Finder field(String label) => find.descendant(
    of: find.widgetWithText(AdmInput, label),
    matching: find.byType(TextField),
  );

  String lastWrite() => server.calls.lastWhere((c) => c.$1 != 'GET').$2;

  Finder select(String label) => find.descendant(
    of: find.widgetWithText(AdmSelect, label),
    matching: find.byType(InkWell),
  );

  Future<void> choose(WidgetTester t, String label, String option) async {
    await t.ensureVisible(select(label));
    await t.tap(select(label));
    await _run(t, 500);
    await t.tap(find.text(option).last);
    await _run(t, 500);
  }

  test('Assessments show only for assessment.view', () {
    expect(permittedModules(const AuthUser(id: 1, name: 'T')), isEmpty);
    expect(permittedModules(user).map((m) => m.id), ['Assessments']);
  });

  testWidgets('the list shows the row, the tabs and the type filter', (
    t,
  ) async {
    server = _Server();
    await show(t, const AssessmentsScreen(), user);
    expect(find.text('Numbers test'), findsOneWidget);
    expect(find.textContaining('Chapter Test #2'), findsOneWidget);
    expect(find.text('1 ch · 2 Q'), findsOneWidget);
    await t.ensureVisible(find.text('Published').first);
    await t.tap(find.text('Published').first);
    await _run(t);
    expect(server.calls.any((c) => c.$3['status'] == 'published'), isTrue);
    await t.tap(find.text('Type'));
    await _run(t, 400);
    await t.tap(find.text('Monthly Test').last);
    await _run(t);
    expect(server.calls.any((c) => c.$3['type_id'] == 2), isTrue);
    await done(t);
  });

  testWidgets('add shows only with assessment.add', (t) async {
    server = _Server()..canAdd = false;
    await show(t, const AssessmentsScreen(), user);
    expect(find.byTooltip('Add assessment'), findsNothing);
    await done(t);
    server = _Server();
    await show(t, const AssessmentsScreen(), user);
    expect(find.byTooltip('Add assessment'), findsOneWidget);
    await done(t);
  });

  testWidgets('the form asks for type, title, board, class and subject first', (
    t,
  ) async {
    server = _Server();
    await show(t, const AssessmentFormScreen(), user);
    await t.tap(find.text('Save assessment'));
    await _run(t, 400);
    expect(find.text('Select an assessment type.'), findsOneWidget);
    await choose(t, 'Type', 'Chapter Test');
    await t.tap(find.text('Save assessment'));
    await _run(t, 400);
    expect(find.text('Please enter the title.'), findsOneWidget);
    await t.enterText(field('Title'), 'Numbers test');
    await t.tap(find.text('Save assessment'));
    await _run(t, 400);
    expect(find.text('Choose the board.'), findsOneWidget);
    expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
    await done(t);
  });

  testWidgets(
    'a numbered type shows Test no.; a valid form is sent and opens Manage',
    (t) async {
      server = _Server();
      int? popped;
      await show(
        t,
        Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => popped = await Navigator.of(c).push<int>(
                  MaterialPageRoute(
                    builder: (_) => const AssessmentFormScreen(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        user,
      );
      await t.tap(find.text('open'));
      await _run(t);
      expect(find.text('Test no.'), findsNothing);
      await choose(t, 'Type', 'Chapter Test');
      expect(find.text('Test no.'), findsOneWidget);
      await choose(t, 'Test no.', '2');
      await t.enterText(field('Title'), 'Numbers test');
      await choose(t, 'Board', 'CBSE');
      await choose(t, 'Class', 'Class 5');
      await choose(t, 'Subject', 'Maths');
      await t.ensureVisible(find.text('Save assessment'));
      await t.tap(find.text('Save assessment'));
      await _run(t);
      final b = server.lastBody as Map;
      expect(lastWrite(), '/console/assessments');
      expect(b['assessment_type_id'], 1);
      expect(b['sequence_no'], 2);
      expect(b['board_id'], 3);
      expect(b['grade_id'], 4);
      expect(b['subject_id'], 6);
      expect(b['scoring_strategy'], 'best');
      expect(popped, 9);
      await done(t);
    },
  );

  testWidgets('a type that is not numbered sends no test number', (t) async {
    server = _Server();
    await show(t, const AssessmentFormScreen(), user);
    await choose(t, 'Type', 'Monthly Test');
    expect(find.text('Test no.'), findsNothing);
    await t.enterText(field('Title'), 'July');
    await choose(t, 'Board', 'CBSE');
    await choose(t, 'Class', 'Class 5');
    await choose(t, 'Subject', 'Maths');
    await t.ensureVisible(find.text('Save assessment'));
    await t.tap(find.text('Save assessment'));
    await _run(t);
    expect((server.lastBody as Map)['sequence_no'], isNull);
    await done(t);
  });

  testWidgets('editing starts with the saved values and posts to update', (
    t,
  ) async {
    server = _Server();
    await show(t, const AssessmentFormScreen(id: 5), user);
    expect(find.text('CBSE'), findsOneWidget);
    expect(find.text('Class 5'), findsOneWidget);
    expect(
      t.widget<TextField>(field('Title')).controller!.text,
      'Numbers test',
    );
    await t.enterText(field('Title'), 'Numbers test 2');
    await _run(t, 300);
    await t.ensureVisible(find.text('Save changes'));
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(lastWrite(), '/console/assessments/5/update');
    expect((server.lastBody as Map)['title'], 'Numbers test 2');
    expect((server.lastBody as Map)['sequence_no'], 2);
    await done(t);
  });

  testWidgets('the server\'s message shows when it refuses', (t) async {
    server = _Server()..failStatus = 422;
    await show(t, const AssessmentFormScreen(id: 5), user);
    await t.enterText(field('Title'), 'X');
    await _run(t, 300);
    await t.tap(find.text('Save changes'));
    await _run(t);
    expect(find.text('The title field is required.'), findsWidgets);
    await done(t);
  });

  testWidgets(
    'Manage shows the summary; Publish and Move to draft call the server',
    (t) async {
      server = _Server();
      await show(t, const AssessmentManageScreen(id: 5), user);
      expect(find.text('Numbers test'), findsWidgets);
      expect(find.text('7'), findsOneWidget); // total marks
      expect(find.text('Numbers'), findsWidgets);
      await t.ensureVisible(find.text('Publish'));
      await t.tap(find.text('Publish'));
      await _run(t);
      expect(
        server.calls.any((c) => c.$2 == '/console/assessments/5/publish'),
        isTrue,
      );
      expect(find.text('Move to draft'), findsOneWidget);
      await t.tap(find.text('Move to draft'));
      await _run(t);
      expect(
        server.calls.any((c) => c.$2 == '/console/assessments/5/unpublish'),
        isTrue,
      );
      await done(t);
    },
  );

  testWidgets('Manage without permissions has no buttons', (t) async {
    server = _Server()
      ..canAdd = false
      ..canEdit = false
      ..canDelete = false;
    await show(t, const AssessmentManageScreen(id: 5), user);
    expect(find.text('Publish'), findsNothing);
    expect(find.text('Choose chapters'), findsNothing);
    expect(find.text('Add reading material'), findsNothing);
    expect(find.text('Delete assessment'), findsNothing);
    expect(find.byTooltip('Edit assessment'), findsNothing);
    expect(find.text('Notes'), findsOneWidget);
    await done(t);
  });

  testWidgets('chapters are ticked and sent together', (t) async {
    server = _Server();
    await show(t, const AssessmentManageScreen(id: 5), user);
    await t.ensureVisible(find.text('Choose chapters'));
    await t.tap(find.text('Choose chapters'));
    await _run(t, 500);
    await t.tap(find.text('Fractions'));
    await _run(t, 300);
    await t.tap(find.text('Save chapters'));
    await _run(t);
    expect(lastWrite(), '/console/assessments/5/chapters');
    expect((server.lastBody as Map)['chapter_ids'], [11, 12]);
    await done(t);
  });

  testWidgets('a reading material needs a title and a file or a link', (
    t,
  ) async {
    server = _Server();
    await show(t, const AssessmentManageScreen(id: 5), user);
    await t.ensureVisible(find.text('Add reading material'));
    await t.tap(find.text('Add reading material'));
    await _run(t, 500);
    await t.tap(find.text('Add').last);
    await _run(t, 300);
    expect(find.text('Please enter the title.'), findsOneWidget);
    await t.enterText(
      find.descendant(
        of: find.widgetWithText(AdmInput, 'Title'),
        matching: find.byType(TextField),
      ),
      'Notes 2',
    );
    await t.tap(find.text('Add').last);
    await _run(t, 300);
    expect(find.text('Add a file or a link.'), findsOneWidget);
    await t.enterText(
      find.descendant(
        of: find.widgetWithText(AdmInput, 'Link (optional)'),
        matching: find.byType(TextField),
      ),
      'https://x.test/two',
    );
    await t.tap(find.text('Add').last);
    await _run(t);
    expect(lastWrite(), '/console/assessments/5/materials');
    final f = {
      for (final e in (server.lastBody as FormData).fields) e.key: e.value,
    };
    expect(f['title'], 'Notes 2');
    expect(f['external_url'], 'https://x.test/two');
    await done(t);
  });

  testWidgets(
    'questions: marks can be set or cleared and removing asks first',
    (t) async {
      server = _Server();
      await show(
        t,
        const AssessmentQuestionsScreen(id: 5, title: 'Numbers test'),
        user,
      );
      expect(find.text('1. Q1'), findsOneWidget);
      expect(find.text('2.0 marks'), findsOneWidget);
      await t.tap(find.byTooltip('Set marks'));
      await _run(t, 400);
      await t.enterText(
        find.descendant(
          of: find.widgetWithText(AdmInput, 'Marks (empty = 2.0)'),
          matching: find.byType(TextField),
        ),
        '5',
      );
      await t.tap(find.text('Save'));
      await _run(t);
      expect(lastWrite(), '/console/assessments/5/questions/marks');
      expect((server.lastBody as Map)['question_id'], 21);
      expect((server.lastBody as Map)['marks_override'], 5.0);
      await t.tap(find.byTooltip('Remove question'));
      await _run(t, 400);
      expect(find.text('Remove this question?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await _run(t, 400);
      expect(server.calls.any((c) => c.$2.endsWith('/detach')), isFalse);
      await done(t);
    },
  );

  testWidgets('questions: Add and Edit buttons follow the permissions', (
    t,
  ) async {
    server = _Server()
      ..canAdd = false
      ..canEdit = false;
    await show(
      t,
      const AssessmentQuestionsScreen(id: 5, title: 'Numbers test'),
      user,
    );
    expect(find.byTooltip('Add questions from the bank'), findsNothing);
    expect(find.byTooltip('Set marks'), findsNothing);
    expect(find.byTooltip('Remove question'), findsNothing);
    await done(t);
  });

  testWidgets('the bank: tick two questions and add them', (t) async {
    server = _Server();
    await show(t, const AssessmentBankScreen(id: 5), user);
    expect(find.text('B1'), findsOneWidget);
    expect(find.text('Add questions'), findsOneWidget);
    await t.tap(find.text('B1'));
    await t.tap(find.text('B2'));
    await _run(t, 300);
    expect(find.text('Add 2 questions'), findsOneWidget);
    await t.tap(find.text('Add 2 questions'));
    await _run(t);
    expect(lastWrite(), '/console/assessments/5/questions/attach');
    expect((server.lastBody as Map)['question_ids'], [31, 32]);
    await done(t);
  });

  testWidgets('delete asks first', (t) async {
    server = _Server();
    await show(t, const AssessmentManageScreen(id: 5), user);
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await _run(t, 300);
    await t.tap(find.text('Delete assessment'));
    await _run(t, 400);
    expect(find.text('Delete this assessment?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _run(t, 400);
    expect(server.calls.any((c) => c.$1 == 'DELETE'), isFalse);
    await done(t);
  });
}
