// "Recent scores" on Home, from rows captured from the local server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/home/data/dashboard.dart';

void main() {
  test('score rows are read from dashboard.bars', () {
    final bars = jsonDecode(
      File('test/fixtures/score_bars.json').readAsStringSync(),
    );
    final d = Dashboard.fromData({
      'dashboard': {'bars': bars},
    });

    expect(d.scores, hasLength(3));
    expect(d.scores.first.label, contains('Level'));
    expect(d.scores.first.when, isNotNull);
    expect(
      d.scores.map((s) => s.percent),
      everyElement(inInclusiveRange(0, 100)),
    );
  });

  test('no scores yet, or odd values, never break the screen', () {
    expect(Dashboard.fromData({}).scores, isEmpty);
    final odd = ScoreBar.fromJson({'label': 'x', 'value': 70.6});
    expect(odd.percent, 71);
    expect(ScoreBar.fromJson({'value': 140}).percent, 100);
  });
}
