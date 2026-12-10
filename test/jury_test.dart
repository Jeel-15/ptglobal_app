// The Jury tab of an upload contest on the phone: blind scoring, assigning, moderation, results.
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
import 'package:ptglobal_app/features/staff/contests/jury_entries_screen.dart';
import 'package:ptglobal_app/features/staff/contests/jury_screen.dart';
import 'package:ptglobal_app/features/staff/ui/admin_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <(String, String)>[];
  Object? lastBody;
  bool manage = true;
  bool publish = true;
  bool redact = false;
  bool published = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add((o.method, o.path));
    var message = 'ok';
    Object data = <String, dynamic>{};
    Map<String, dynamic> meta = {};
    const base = '/console/contests/5/jury';
    switch (o.path) {
      case base:
        data = {
          'mode': 'online',
          'modes': [
            {'key': 'online', 'label': 'Online'},
            {'key': 'offline', 'label': 'Offline'},
          ],
          'allows_score': true,
          'has_zip': false,
          'results_published': published,
          'jurors_per_entry': 2,
          'rubric': [
            {
              'id': 11,
              'criteria': 'Idea',
              'hint': 'Is it original?',
              'max_marks': 6,
            },
            {'id': 12, 'criteria': 'Style', 'hint': '', 'max_marks': 4},
          ],
          'rubric_max': 10,
          'stats': {
            'entries': 3,
            'fully_scored': 1,
            'in_progress': 1,
            'pending': 1,
            'open_moderation': 1,
            'active_jurors': 2,
            'completion_pct': 33,
          },
          'categories': [],
          'can': {
            'manage': manage,
            'score': true,
            'publish': publish,
            'suspend': manage,
            'zip': false,
          },
        };
      case '$base/mode':
        lastBody = o.data;
      case '$base/entries':
        data = {
          'entries': [
            {
              'id': 71,
              'entry': 'Entry 0071',
              'jurors': [
                {'user_id': 9, 'name': 'Juror Jay', 'score': null},
              ],
              'assigned': 1,
              'scored': 0,
              'need': 2,
              'avg': null,
              'status': 'pending',
              'status_label': 'Not started',
              'mine': true,
              'my_score': null,
              'can_score': true,
            },
          ],
          'pool': [
            {'user_id': 9, 'name': 'Juror Jay'},
            {'user_id': 10, 'name': 'Juror Kim'},
          ],
        };
        meta = {'current_page': 1, 'last_page': 1, 'total': 1};
      case '$base/assign':
        lastBody = o.data;
      case '$base/entries/71/score' when o.method == 'GET':
        data = {
          'submission_id': 71,
          'entry': 'Entry 0071',
          'file': {
            'kind': 'pdf',
            'label': 'Entry 0071.pdf',
            'pages': 2,
            'size': '1 MB',
            'has_file': true,
            'path': '/console/contests/5/submissions/71/file',
          },
          'rubric': [
            {
              'id': 11,
              'criteria': 'Idea',
              'hint': 'Is it original?',
              'max_marks': 6,
            },
            {'id': 12, 'criteria': 'Style', 'hint': '', 'max_marks': 4},
          ],
          'rubric_max': 10,
          'scores': [],
          'comment': null,
          'raise_veto': false,
          'queue_position': 1,
          'queue_total': 3,
          'queue': [],
        };
      case '$base/entries/71/score':
        lastBody = o.data;
        message = 'Evaluation submitted.';
      case '$base/moderation':
        data = {
          'items': [
            {
              'id': 3,
              'submission_id': 71,
              'entry': 'Entry 0071',
              'flag': 'veto',
              'reason': 'Veto raised',
              'detail': 'Copied work',
              'student_id': redact ? null : 4,
              'student': redact ? null : 'Asha Patel',
              'campus': redact ? null : 'Demo School',
              'suspended': false,
            },
          ],
        };
      case '$base/moderation/resolve':
        lastBody = o.data;
      case '$base/results':
        data = {
          'published': published,
          'results': [
            {
              'rank': 1,
              'id': 71,
              'entry': 'Entry 0071',
              'student': redact ? null : 'Asha Patel',
              'campus': null,
              'avg': 9.5,
              'status_label': 'Ready',
              'tone': 'ok',
            },
          ],
        };
      case '$base/publish':
        published = true;
        message = 'Results published.';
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
    name: 'Jury',
    permissions: {'contest.view', 'contest.score'},
  );

  testWidgets('the overview shows progress; mode changes only for a manager', (
    t,
  ) async {
    server = _Server();
    await show(t, const JuryScreen(id: 5, name: 'Essay Contest'), user);
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('Marking sheet'), findsOneWidget);
    await t.tap(find.text('How entries are judged'));
    await _run(t, 400);
    await t.tap(find.text('Offline'));
    await _run(t);
    expect((server.lastBody as Map)['jury_mode'], 'offline');
    await done(t);

    server = _Server()..manage = false;
    await show(t, const JuryScreen(id: 5, name: 'Essay Contest'), user);
    await t.tap(find.text('How entries are judged'));
    await _run(t, 400);
    expect(find.text('Offline'), findsNothing);
    await done(t);
  });

  testWidgets(
    'a juror scores an entry: marks are checked, then sent by criterion',
    (t) async {
      server = _Server();
      await show(t, const JuryScoreScreen(contest: 5, submission: 71), user);
      expect(find.text('Entry 0071'), findsWidgets);
      expect(find.text('Open the entry'), findsOneWidget);
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), '9'); // over the 6 marks of Idea
      await t.enterText(fields.at(1), '3');
      await _run(t, 300);
      await t.tap(find.textContaining('Submit marks'));
      await _run(t, 400);
      expect(find.textContaining('must be 0 to 6'), findsOneWidget);
      expect(server.calls.any((c) => c.$1 == 'POST'), isFalse);
      await t.enterText(fields.at(0), '5');
      await _run(t, 300);
      await t.tap(find.textContaining('Submit marks'));
      await _run(t);
      final body = server.lastBody as Map;
      expect(body['scores'], {'11': 5, '12': 3});
      expect(body['raise_veto'], false);
      await done(t);
    },
  );

  testWidgets('the entry list shows jurors; a manager can assign one', (
    t,
  ) async {
    server = _Server();
    await show(
      t,
      const JuryEntriesScreen(id: 5, name: 'Essay', canManage: true),
      user,
    );
    expect(find.text('Entry 0071'), findsOneWidget);
    expect(find.textContaining('Juror Jay'), findsOneWidget);
    await t.tap(find.text('Entry 0071'));
    await _run(t, 400);
    expect(find.text('Score this entry'), findsOneWidget);
    await t.tap(find.text('Assign Juror Kim'));
    await _run(t);
    final body = server.lastBody as Map;
    expect(body['mode'], 'manual');
    expect(body['user_id'], 10);
    expect(body['submission_id'], 71);
    await done(t);
  });

  testWidgets(
    'moderation: a jury-only viewer sees no student name or buttons',
    (t) async {
      server = _Server()..redact = true;
      await show(
        t,
        const JuryModerationScreen(id: 5, canManage: false, canSuspend: false),
        user,
      );
      expect(find.text('Entry 0071'), findsOneWidget);
      expect(find.textContaining('Asha'), findsNothing);
      expect(find.text('Resolve'), findsNothing);
      await done(t);

      server = _Server();
      await show(
        t,
        const JuryModerationScreen(id: 5, canManage: true, canSuspend: true),
        user,
      );
      expect(find.textContaining('Asha Patel'), findsOneWidget);
      expect(find.text('Suspend student'), findsOneWidget);
      await t.tap(find.text('Reject entry'));
      await _run(t, 400);
      await t.tap(find.text('Reject').last);
      await _run(t);
      expect((server.lastBody as Map)['action'], 'reject');
      await done(t);
    },
  );

  testWidgets(
    'results: Publish shows only for a role that may, and asks first',
    (t) async {
      server = _Server()..publish = false;
      await show(t, const JuryResultsScreen(id: 5, canPublish: false), user);
      expect(find.text('Asha Patel'), findsOneWidget);
      expect(find.text('Publish results'), findsNothing);
      await done(t);

      server = _Server();
      await show(t, const JuryResultsScreen(id: 5, canPublish: true), user);
      await t.tap(find.text('Publish results'));
      await _run(t, 400);
      expect(server.calls.any((c) => c.$2.endsWith('/publish')), isFalse);
      await t.tap(find.text('Publish').last);
      await _run(t);
      expect(server.calls.any((c) => c.$2.endsWith('/publish')), isTrue);
      await done(t);
    },
  );
}
