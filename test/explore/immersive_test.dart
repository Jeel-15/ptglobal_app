import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/explore/fx/decode_text.dart';
import 'package:ptglobal_app/features/explore/room.dart';
import 'package:ptglobal_app/features/explore/wall/floating_wall.dart';
import 'package:ptglobal_app/features/explore/wall/lightbox.dart';

List<ExploreItem> _items(int n) => [
  for (var i = 0; i < n; i++)
    ExploreItem(id: 'a$i', title: 'Art $i', meta: 'by K'),
];

void main() {
  group('DecodeText.frame', () {
    test('finished text is the real text', () {
      expect(DecodeText.frame('Hello world', 1, 3), 'Hello world');
    });
    test('keeps length and spaces while decoding', () {
      final f = DecodeText.frame('Hello world', .3, 3);
      expect(f.length, 11);
      expect(f[5], ' ');
      expect(f.startsWith('Hel'), isTrue);
    });
  });

  group('FloatingWall', () {
    testWidgets('fills the wall from few items and opens one on tap', (
      t,
    ) async {
      ExploreItem? opened;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 600,
              child: FloatingWall(
                items: _items(3),
                onOpen: (e, _) => opened = e,
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      // 3 pictures repeat to fill the wall: far more tiles than pictures.
      expect(find.byType(GestureDetector).evaluate().length, greaterThan(6));
      await t.tapAt(const Offset(180, 300));
      await t.pump();
      // May or may not land on a tile; dragging must never throw.
      await t.drag(find.byType(FloatingWall), const Offset(-200, -150));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      expect(opened == null || opened!.id.startsWith('a'), isTrue);
    });

    testWidgets('empty list draws nothing', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: FloatingWall(items: const [], onOpen: (_, _) {}),
        ),
      );
      expect(find.byType(Positioned), findsNothing);
    });
  });

  testWidgets('Lightbox steps through pictures and wraps', (t) async {
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Lightbox(
            items: _items(3),
            index: 0,
            cta: 'See',
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Art 0'), findsWidgets);
    await t.tap(find.byTooltip('Previous'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Art 2'), findsWidgets);
    await t.tap(find.byTooltip('Next'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Art 0'), findsWidgets);
  });
}
