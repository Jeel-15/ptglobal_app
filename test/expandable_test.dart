import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/ui.dart';
import 'package:ptglobal_app/features/contests/presentation/contest_blocks.dart';

/// Regression: tapping "Read more" in the contest About card used to blank the
/// page and block scrolling (unbounded-height OverflowBox inside a sliver).
Widget _host(Widget child, ScrollController c) => MaterialApp(
  home: Scaffold(
    body: CustomScrollView(
      controller: c,
      slivers: [
        const SliverAppBar(pinned: true, expandedHeight: 200),
        SliverPadding(
          padding: const EdgeInsets.all(20),
          sliver: SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: KeyedSubtree(key: const ValueKey('tab'), child: child),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 600)),
      ],
    ),
  ),
);

String get _long =>
    '<p>${List.filled(60, 'The quick brown fox jumps over the lazy dog.').join(' ')}</p>'
    '<ul>${List.filled(8, '<li>Benefit item with <strong>bold</strong> text</li>').join()}</ul>';

void main() {
  testWidgets(
    'long content: Read more expands, no errors, page still scrolls',
    (t) async {
      final c = ScrollController();
      await t.pumpWidget(_host(ExpandableBlock(child: HtmlLite(_long)), c));
      await t.pumpAndSettle();
      expect(find.text('Read more'), findsOneWidget);

      await t.tap(find.text('Read more'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Show less'), findsOneWidget);

      // The page must still be scrollable afterwards.
      final before = c.offset;
      await t.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await t.pumpAndSettle();
      expect(c.offset, greaterThan(before));

      await t.ensureVisible(find.text('Show less'));
      await t.pumpAndSettle();
      await t.tap(find.text('Show less'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Read more'), findsOneWidget);
    },
  );

  testWidgets('short content shows in full without a toggle', (t) async {
    final c = ScrollController();
    await t.pumpWidget(
      _host(const ExpandableBlock(child: HtmlLite('<p>Short text.</p>')), c),
    );
    await t.pumpAndSettle();
    expect(find.text('Short text.'), findsOneWidget);
    expect(find.text('Read more'), findsNothing);
  });
}
