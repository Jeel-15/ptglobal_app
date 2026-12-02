import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/widgets.dart';

void main() {
  testWidgets('long button labels stay inside the button (no overflow)', (
    tester,
  ) async {
    for (final label in [
      'Retake Level 1 · attempt 3 of 3',
      'Complete payment · INR 1,180.00 incl. GST',
      'Leaderboard',
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              child: ChunkyButton(
                label: label,
                icon: Icons.check_circle_rounded,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: label);
      final text = tester.getRect(find.text(label.toUpperCase()));
      final btn = tester.getRect(find.byType(ChunkyButton));
      expect(
        text.left >= btn.left && text.right <= btn.right,
        true,
        reason: label,
      );
    }
  });
}
