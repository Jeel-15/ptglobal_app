// Choosing a file must not submit it: an entry cannot be replaced.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/submissions/submission_panel.dart';

void main() {
  testWidgets('entry is sent only after Submit', (tester) async {
    bool? agreed;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => agreed = await confirmEntry(
              context,
              'a very long file name of my painting entry final version.jpg',
              86 * 1024,
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );

    for (final (button, expected) in [('Cancel', false), ('Submit', true)]) {
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.textContaining('86 KB'), findsOneWidget);
      expect(find.textContaining('cannot be replaced'), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(agreed, expected);
    }
  });
}
