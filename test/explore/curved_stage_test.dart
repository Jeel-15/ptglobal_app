import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/explore/stage/curved_stage.dart';
import 'package:ptglobal_app/features/explore/stage/stage_math.dart';

void main() {
  group('StageMath', () {
    test('middle card is flat, bright and full size', () {
      final f = StageMath.frame(0, StageSpec.cinematic, 300);
      expect(f.x, 0);
      expect(f.z, 0);
      expect(f.turn, 0);
      expect(f.scale, greaterThanOrEqualTo(1));
      expect(f.dim, 0);
      expect(f.opacity, 1);
    });

    test('side cards move out, back, turn, dim and shrink', () {
      final f = StageMath.frame(1, StageSpec.cinematic, 300);
      expect(f.x, greaterThan(0));
      expect(f.z, lessThan(0));
      expect(f.turn, lessThan(0));
      expect(f.scale, lessThan(1));
      expect(f.dim, greaterThan(0));
      final g = StageMath.frame(-1, StageSpec.cinematic, 300);
      expect(g.x, closeTo(-f.x, 1e-6));
    });

    test('cards beyond reach fade out', () {
      expect(StageMath.frame(4, StageSpec.cinematic, 300).opacity, 0);
    });

    test('flat spec has no depth or turn', () {
      final f = StageMath.frame(1, StageSpec.cinematic.flat, 300);
      expect(f.z, 0);
      expect(f.turn, 0);
    });

    test('visible draws far cards first and stays in range', () {
      final v = StageMath.visible(0, 3, 2);
      expect(v.last, 0);
      expect(v.every((i) => i >= 0 && i < 3), isTrue);
      expect(StageMath.visible(0, 0, 2), isEmpty);
    });

    test('nearest clamps', () {
      expect(StageMath.nearest(5.4, 3), 2);
      expect(StageMath.nearest(-1, 3), 0);
      expect(StageMath.nearest(1.4, 0), 0);
    });
  });

  group('CurvedStage', () {
    Widget host(
      List<String> items, {
      void Function(String, int)? onOpen,
      void Function(int)? onSettle,
      bool reduce = false,
    }) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                child: CurvedStage<String>(
                  items: items,
                  label: 'Contests',
                  itemLabel: (s) => s,
                  onOpen: onOpen,
                  onSettle: onSettle,
                  itemBuilder: (_, s, _) => Center(child: Text(s)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('empty list draws nothing', (t) async {
      await t.pumpWidget(host([]));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('one item shows and opens on tap', (t) async {
      String? opened;
      await t.pumpWidget(host(['A'], onOpen: (s, _) => opened = s));
      expect(find.text('A'), findsOneWidget);
      await t.tap(find.text('A'));
      expect(opened, 'A');
    });

    testWidgets('swipe moves to the next card', (t) async {
      int? settled;
      await t.pumpWidget(host(['A', 'B', 'C'], onSettle: (i) => settled = i));
      await t.fling(
        find.byType(CurvedStage<String>),
        const Offset(-300, 0),
        1200,
      );
      await t.pumpAndSettle();
      expect(settled, isNotNull);
      expect(settled, greaterThan(0));
    });

    testWidgets('reduce motion still works', (t) async {
      await t.pumpWidget(host(['A', 'B'], reduce: true));
      expect(find.text('A'), findsOneWidget);
    });
  });
}
