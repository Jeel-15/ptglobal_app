// Upload contests: jury standings, the student's own result, and question
// video that stays inside the app.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/quiz/question_media.dart';
import 'package:ptglobal_app/features/results/results_repository.dart';
import 'package:ptglobal_app/features/submissions/own_result.dart';

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'success': true,
      'message': 'ok',
      'data': {
        'kind': 'upload',
        'boards': [
          {
            'category': {'id': 2, 'name': 'School (Class 8-11)'},
            'rows': [
              {'rank': 1, 'name': 'Asha', 'marks': 27, 'max_score': 30},
            ],
          },
        ],
      },
    }),
    200,
    headers: {
      'content-type': ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

Future<void> _show(
  WidgetTester tester,
  Map<String, dynamic> data, [
  void Function(String)? onCertificate,
]) => tester.pumpWidget(
  MaterialApp(
    theme: buildPtgTheme(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: OwnResult(data: data, onCertificate: onCertificate ?? (_) {}),
      ),
    ),
  ),
);

void main() {
  test('standings of an upload contest are read category-wise', () async {
    final repo = ResultsRepository(
      ApiClient(
        readToken: () => 't',
        dio: Dio(
          BaseOptions(baseUrl: 'http://x/api/v1', validateStatus: (_) => true),
        )..httpClientAdapter = _Server(),
      ),
    );
    final d = await repo.leaderboard('c1');
    expect(d.rows, isEmpty);
    expect(d.boards.single.title, 'School (Class 8-11)');
    expect(d.boards.single.rows.single['name'], 'Asha');
  });

  testWidgets('own jury result shows score, rank and certificate', (
    tester,
  ) async {
    String? opened;
    await _show(tester, {
      'results_published': true,
      'submission': {'uuid': 's'},
      'result': {
        'avg': 27,
        'max_score': 30,
        'percent': 90,
        'rank': 1,
        'category': 'School',
        'is_winner': true,
        'winner_rank': 1,
        'certificate': {'uuid': 'cert-1'},
      },
    }, (u) => opened = u);
    expect(find.text('Jury score: 27 / 30 (90%)'), findsOneWidget);
    expect(find.text('Category rank: #1 · School'), findsOneWidget);
    expect(find.text('Winner #1'), findsOneWidget);
    await tester.tap(find.text('VIEW CERTIFICATE'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(opened, 'cert-1');
  });

  testWidgets('before results only the waiting note shows', (tester) async {
    await _show(tester, {
      'results_published': false,
      'submission': {'uuid': 's'},
      'result': null,
    });
    expect(find.textContaining('after organisers publish'), findsOneWidget);
    expect(find.text('Your result'), findsNothing);
  });

  test('question video uses the same player choice as the website', () {
    expect(
      questionVideoPage('https://youtu.be/abc123XYZ'),
      contains('youtube.com/embed/abc123XYZ'),
    );
    expect(
      questionVideoPage('https://vimeo.com/12345'),
      contains('player.vimeo.com/video/12345'),
    );
    final file = questionVideoPage('https://x.test/a.mp4?x="><script>');
    expect(file, contains('<video'));
    expect(file, isNot(contains('<script>')));
  });
}
