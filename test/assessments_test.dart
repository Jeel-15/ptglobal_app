// Assessments: list, detail, taking one in the quiz player, result + health.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/assessments/assessment_detail_screen.dart';
import 'package:ptglobal_app/features/assessments/assessments_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final path = o.uri.path.replaceFirst('/api/v1', '');
    calls.add('${o.method} $path');
    Object data = <String, Object>{};
    if (path == '/assessments') {
      data = {
        'assessments': [
          {
            'uuid': 'a1',
            'title': 'Monthly Science',
            'type': 'Monthly #2',
            'scope': 'Class 8 · Science',
            'questions': 1,
            'duration': 'Untimed',
          },
        ],
        'types': [
          {'code': 'monthly', 'name': 'Monthly'},
        ],
        'subjects': [
          {'id': 4, 'name': 'Science'},
        ],
      };
    } else if (path == '/assessments/a1') {
      data = {
        'title': 'Monthly Science',
        'type': 'Monthly #2',
        'scope': 'Test Board · Class 8',
        'questions': 1,
        'eligible': true,
        'instructions': 'Read carefully.',
        'pass_percentage': 40,
        'history': <Object>[],
        'materials': <Object>[],
      };
    } else if (path.endsWith('/start')) {
      data = {
        'attempt': {'uuid': 't1', 'level_name': 'Monthly Science'},
        'play': {
          'attempt_uuid': 't1',
          'untimed': true,
          'remaining_seconds': 0,
          'duration_minutes': 0,
          'play_settings': {
            'show_timer': false,
            'auto_submit_on_expiry': false,
          },
          'questions': [
            {
              'id': 7,
              'type': 'mcq',
              'answer_mode': 'single',
              'statement': '2 + 2 ?',
              'marks': 2,
              'options': [
                {'id': 1, 'text': 'Four'},
                {'id': 2, 'text': 'Five'},
              ],
            },
          ],
          'passages': <Object>[],
        },
      };
    } else if (path.endsWith('/submit')) {
      data = {
        'attempt': {'uuid': 't1'},
      };
    } else if (path.endsWith('/result')) {
      data = {
        'scope_label': 'Monthly #2 · Science',
        'attempt': {
          'number': 1,
          'score': 2,
          'max_score': 2,
          'percent': 100,
          'accuracy': 100,
          'time_taken': '0:12',
          'passed': true,
        },
        'health': {
          'health_label': '82%',
          'grade': 'A',
          'overall_label': '100%',
          'percentile_label': '100%',
          'rank': 1,
          'cohort_size': 3,
          'dimensions': <Object>[],
          'chapters': [
            {'name': 'Numbers', 'accuracy_label': '100%', 'band': 'Strong'},
          ],
          'time': {'scored': 0},
          'gaps': <Object>[],
          'trend': <Object>[],
          'next': null,
        },
        'certificate': {'uuid': 'c1'},
      };
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'ok',
        'data': data,
        'meta': {'last_page': 1},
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

Future<_Server> _show(WidgetTester tester, Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final server = _Server();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 1600);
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
          data: MediaQuery.of(c).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await _run(tester);
  return server;
}

Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('list shows assessments with their filters', (tester) async {
    await _show(tester, const AssessmentsScreen());
    expect(find.text('Monthly Science'), findsOneWidget);
    expect(find.text('1 questions · Untimed'), findsOneWidget);
    expect(find.text('All subjects'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('take an untimed assessment and read the result', (tester) async {
    final server = await _show(
      tester,
      const AssessmentDetailScreen(uuid: 'a1'),
    );
    expect(find.text('Read carefully.'), findsOneWidget);
    await tester.tap(find.text('START ASSESSMENT'));
    await _run(tester);
    expect(find.text('Four'), findsOneWidget);

    await tester.tap(find.text('Four'));
    await _run(tester);
    expect(server.calls, contains('POST /assessments/a1/attempts/t1/answer'));
    // Untimed: it must not submit by itself.
    expect(
      server.calls,
      isNot(contains('POST /assessments/a1/attempts/t1/submit')),
    );

    await tester.tap(find.textContaining('SUBMIT').first);
    await _run(tester);
    await tester.tap(find.text('Submit'));
    await _run(tester);
    expect(server.calls, contains('POST /assessments/a1/attempts/t1/submit'));
    expect(find.text('Academic health'), findsOneWidget);
    expect(find.text('82%'), findsOneWidget);
    expect(find.text('VIEW CERTIFICATE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });
}
