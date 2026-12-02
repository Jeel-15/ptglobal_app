// The exam screen against a fake server: slow and broken networks must never
// lose an answer, and every question type must fit on a small phone.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/quiz/quiz_player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _q(int id, String mode, String type, {Map? extra}) => {
  'id': id,
  'type': type,
  'type_label': type,
  'mode': mode,
  'statement':
      'Question $id: a fairly long statement that has to wrap onto several '
      'lines on a small phone screen without breaking the layout.',
  'marks': 2,
  'options': [],
  'blanks': [],
  'match': {'left': [], 'right': []},
  'order_items': [],
  'media': [],
  'selected': [],
  'response': [],
  ...?extra,
};

final _questions = [
  _q(1, 'text', 'short_answer'),
  _q(
    2,
    'options',
    'mcq',
    extra: {
      'options': [
        for (var i = 1; i <= 4; i++)
          {'id': i, 'text': 'A rather long answer option number $i here'},
      ],
    },
  ),
  _q(3, 'numeric', 'numeric'),
  _q(
    4,
    'blanks',
    'fill_blank',
    extra: {
      'blanks': [
        {'id': 41, 'position': 1},
      ],
    },
  ),
  _q(
    5,
    'match',
    'match',
    extra: {
      'match': {
        'left': [
          {'id': 1, 'text': 'A very long left side item that wraps'},
          {'id': 2, 'text': 'Second'},
        ],
        'right': [
          {'id': 1, 'text': 'A very long right side answer that wraps too'},
          {'id': 2, 'text': 'Two'},
        ],
      },
    },
  ),
  _q(
    6,
    'ordering',
    'ordering',
    extra: {
      // Like the real server: a starting order is already filled in.
      'response': {
        'order': [1, 2, 3, 4],
      },
      'order_items': [
        for (var i = 1; i <= 4; i++) {'id': i, 'text': 'Step number $i'},
      ],
    },
  ),
];

class _Server implements HttpClientAdapter {
  /// question id -> last response body the server stored.
  final saved = <int, Map<String, dynamic>>{};
  final log = <String>[];
  Duration answerDelay = Duration.zero;
  bool offline = false;
  int submits = 0;
  int remaining = 900;
  List<Map<String, dynamic>> questions = _questions;

  ResponseBody _ok(Map<String, dynamic> data) => ResponseBody.fromString(
    jsonEncode({'success': true, 'message': 'ok', 'data': data}),
    200,
    headers: {
      'content-type': ['application/json; charset=utf-8'],
    },
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    log.add(o.path);
    if (o.path.endsWith('/start')) {
      return _ok({
        'submitted': false,
        'attempt': {'uuid': 'a1', 'level_name': 'Level 1'},
        'play': {
          'attempt_uuid': 'a1',
          'remaining_seconds': remaining,
          'duration_minutes': 15,
          'play_settings': {},
          'questions': questions,
          'passages': [],
        },
      });
    }
    if (o.path.endsWith('/answer')) {
      // The body is captured when the request is sent.
      final body = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(o.data)) as Map,
      );
      if (answerDelay > Duration.zero) await Future<void>.delayed(answerDelay);
      if (offline) {
        throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        );
      }
      saved[body['question_id'] as int] = body;
      return _ok({'saved': true, 'remaining_seconds': 800});
    }
    if (o.path.endsWith('/submit')) {
      if (offline) {
        throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        );
      }
      submits++;
      return _ok({'submitted': true});
    }
    return _ok({});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Server server;

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 780),
    double textScale = 1,
    bool keepPrefs = false,
  }) async {
    if (!keepPrefs) SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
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
        child: MaterialApp(
          theme: buildPtgTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: const QuizPlayerScreen(
            contestUuid: 'c1',
            levelId: 1,
            levelName: 'Level 1',
          ),
        ),
      ),
    );
    await _run(tester, 600);
  }

  setUp(() => server = _Server());

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await _run(tester, 4000);
  }

  testWidgets('slow network: the latest typed answer is the one saved', (
    tester,
  ) async {
    server.answerDelay = const Duration(seconds: 1);
    await open(tester);

    await tester.enterText(find.byType(TextField), 'first');
    await _run(tester, 1200); // debounce fired, request in flight
    await tester.enterText(find.byType(TextField), 'first and final');
    await _run(tester, 6000);

    expect((server.saved[1]!['response'] as Map)['text'], 'first and final');
    await close(tester);
  });

  testWidgets('offline at submit: nothing is submitted until answers save', (
    tester,
  ) async {
    await open(tester);
    server.offline = true;
    await tester.enterText(find.byType(TextField), 'typed while offline');
    await _run(tester, 1000);
    expect(find.textContaining('retrying'), findsOneWidget);

    // Jump to the last question and submit.
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await _run(tester, 500);
    await tester.tap(find.text('6'));
    await _run(tester, 500);
    await tester.tap(find.text('REVIEW & SUBMIT'));
    await _run(tester, 500);
    server.answerDelay = const Duration(milliseconds: 200);
    // Connection returns for submit only if the answers went first.
    await tester.tap(find.text('Submit'));
    await _run(tester, 8000);

    expect(server.submits, 0);
    expect(find.textContaining('not saved yet'), findsOneWidget);

    server.offline = false;
    await _run(tester, 5000);
    expect(
      (server.saved[1]!['response'] as Map)['text'],
      'typed while offline',
    );
    await close(tester);
  });

  testWidgets('ordering is only answered once the student chooses it', (
    tester,
  ) async {
    await open(tester);
    Future<void> goToLast() async {
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await _run(tester, 500);
      await tester.tap(find.text('6').last);
      await _run(tester, 600);
    }

    await goToLast();
    expect(find.textContaining('Not answered yet'), findsOneWidget);
    await _run(tester, 2000);
    expect(server.saved[6], isNull);

    await tester.ensureVisible(find.text('KEEP THIS ORDER'));
    await _run(tester, 600);
    await tester.tap(find.text('KEEP THIS ORDER'));
    await _run(tester, 1500);
    expect((server.saved[6]!['response'] as Map)['order'], [1, 2, 3, 4]);
    expect(find.textContaining('Not answered yet'), findsNothing);

    // Resuming the same attempt still shows it as answered.
    await tester.pumpWidget(const SizedBox());
    await _run(tester, 1000);
    await open(tester, keepPrefs: true);
    await goToLast();
    expect(find.textContaining('Not answered yet'), findsNothing);
    await close(tester);
  });

  testWidgets('time up: the exam submits by itself', (tester) async {
    server.remaining = 0;
    await open(tester);
    await _run(tester, 4000);
    expect(server.submits, 1);
    await close(tester);
  });

  testWidgets('resume after closing the app shows the saved answers', (
    tester,
  ) async {
    // What the server sends back for an attempt already in progress.
    server.questions = [
      {
        ..._questions[0],
        'response': {'text': 'what I typed before closing'},
      },
      ..._questions.skip(1),
    ];
    server.remaining = 300;
    await open(tester);
    expect(find.text('what I typed before closing'), findsOneWidget);
    expect(find.textContaining('05:00'), findsOneWidget);
    await _run(tester, 2000);
    expect(server.saved, isEmpty, reason: 'opening must not overwrite');
    await close(tester);
  });

  for (final (label, size, scale) in const [
    ('small phone', Size(320, 640), 1.0),
    ('large font', Size(360, 780), 1.4),
  ]) {
    testWidgets('every question type fits: $label', (tester) async {
      await open(tester, size: size, textScale: scale);
      for (var n = 2; n <= _questions.length; n++) {
        await tester.tap(find.byIcon(Icons.grid_view_rounded));
        await _run(tester, 500);
        await tester.tap(find.text('$n').last);
        await _run(tester, 600);
        expect(tester.takeException(), isNull, reason: 'question $n');
      }
      await close(tester);
    });
  }
}

Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
