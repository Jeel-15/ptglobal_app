// Tappable cards read as one button to a screen reader.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/widgets.dart';

void main() {
  testWidgets('Pressable is one labelled button', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Pressable(
            onTap: () {},
            child: const Column(children: [Text('Science Meet'), Text('Free')]),
          ),
        ),
      ),
    );
    final node = t.getSemantics(find.text('Science Meet'));
    expect(node.label, contains('Science Meet'));
    expect(node.label, contains('Free'));
    expect(node.flagsCollection.isButton, isTrue);
    handle.dispose();
  });
}
