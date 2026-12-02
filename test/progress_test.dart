import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/widgets.dart';
import 'package:ptglobal_app/features/quiz/quiz_player_screen.dart';

List<double> _fills(WidgetTester t) => [
  for (final w in t.widgetList<FractionallySizedBox>(
    find.byType(FractionallySizedBox),
  ))
    w.widthFactor!,
];

/// Regression: the quiz header passed a 0..1 fraction to a widget that takes
/// *segments*, so only the first of five bars ever filled.
void main() {
  testWidgets('value is measured in segments', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SegmentedProgress(count: 5, value: 3)),
      ),
    );
    expect(_fills(t), [1, 1, 1, 0, 0]);
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SegmentedProgress(count: 5, value: 5)),
      ),
    );
    expect(_fills(t), [1, 1, 1, 1, 1]);
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SegmentedProgress(count: 5, value: 2.5)),
      ),
    );
    expect(_fills(t), [1, 1, .5, 0, 0]);
  });

  testWidgets('animated bar settles on the right segments', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SegmentedProgress(count: 5, value: 4, animate: true),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(_fills(t), [1, 1, 1, 1, 0]);
  });

  test('quiz progress: finishing all 5 questions fills all 5 bars', () {
    expect(quizProgressValue(0, false), 0); // just opened
    expect(quizProgressValue(0, true), 1); // Q1 answered
    expect(quizProgressValue(2, false), 2); // on Q3, Q1-2 done
    expect(quizProgressValue(4, true), 5); // Q5 answered -> all full
  });
}
