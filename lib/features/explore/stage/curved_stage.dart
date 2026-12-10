import 'package:flutter/material.dart';

import 'stage_math.dart';

/// Cards on a curved wall: the middle one big and bright, the others turned
/// away and dim. Drag, fling or tap a side card; the arrows do the same for
/// people who would rather not swipe. When it first appears the cards fly in
/// from the depth.
///
/// [itemBuilder] draws one card at full size (it is scaled and turned here).
class CurvedStage<T> extends StatefulWidget {
  const CurvedStage({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.label,
    required this.itemLabel,
    this.onOpen,
    this.onSettle,
    this.spec = StageSpec.cinematic,
    this.initialIndex = 0,
    this.controller,
    this.radius = 20,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// What the stage is ("Contests"): read by a screen reader.
  final String label;
  final String Function(T item) itemLabel;

  /// The middle card was tapped.
  final void Function(T item, int index)? onOpen;

  /// A card settled in the middle.
  final void Function(int index)? onSettle;
  final StageSpec spec;
  final int initialIndex;
  final PageController? controller;

  /// Corner radius of a card (the dimming is clipped to it).
  final double radius;

  @override
  State<CurvedStage<T>> createState() => _StageState<T>();
}

class _StageState<T> extends State<CurvedStage<T>>
    with SingleTickerProviderStateMixin {
  late final PageController _own = PageController(
    initialPage: widget.initialIndex.clamp(0, _last),
  );
  PageController get _c => widget.controller ?? _own;
  late int _index = widget.initialIndex.clamp(0, _last);
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  int get _last => widget.items.isEmpty ? 0 : widget.items.length - 1;

  @override
  void initState() {
    super.initState();
    _in.forward();
  }

  @override
  void dispose() {
    _own.dispose();
    _in.dispose();
    super.dispose();
  }

  void _go(int i) {
    final to = i.clamp(0, _last);
    if (!_c.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.jumpToPage(to);
    } else {
      _c.animateToPage(
        to,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _settled(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    widget.onSettle?.call(i);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final reduce = MediaQuery.disableAnimationsOf(context);
    final spec = reduce ? widget.spec.flat : widget.spec;
    return LayoutBuilder(
      builder: (context, box) {
        // Largest card that fits the box (leave room for the tilt).
        final maxH = box.maxHeight.isFinite ? box.maxHeight * .9 : 400.0;
        var cardW = box.maxWidth * spec.viewport;
        if (cardW / spec.cardAspect > maxH) cardW = maxH * spec.cardAspect;
        final cardH = cardW / spec.cardAspect;
        return Semantics(
          container: true,
          label: widget.label,
          value: '${_index + 1} of ${items.length}',
          increasedValue:
              '${(_index + 2).clamp(1, items.length)} of ${items.length}',
          decreasedValue: '${_index.clamp(1, items.length)} of ${items.length}',
          onIncrease: _index < _last ? () => _go(_index + 1) : null,
          onDecrease: _index > 0 ? () => _go(_index - 1) : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _tap(d.localPosition, box.maxWidth, cardW, spec),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // A faint ring on the floor, like the wall stands in a room.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _RingPainter(cardW: cardW, cardH: cardH),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_c, _in]),
                    builder: (context, _) {
                      final page = _page;
                      final t = reduce
                          ? 1.0
                          : Curves.easeOutCubic.transform(_in.value);
                      return Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // Paint far cards first so the one nearest the
                          // middle is always on top: no side card ever
                          // covers its edges while sliding.
                          for (final i
                              in (StageMath.visible(
                                page,
                                items.length,
                                spec.reach,
                              ).toList()..sort(
                                (a, b) => (b - page).abs().compareTo(
                                  (a - page).abs(),
                                ),
                              )))
                            _card(i, page, cardW, cardH, spec, t),
                        ],
                      );
                    },
                  ),
                ),
                // The drag surface: pages are empty, only the motion counts.
                Positioned.fill(
                  child: PageView.builder(
                    controller: _c,
                    itemCount: items.length,
                    onPageChanged: _settled,
                    itemBuilder: (_, _) => const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  double get _page => _c.hasClients && _c.position.haveDimensions
      ? (_c.page ?? _index.toDouble())
      : _index.toDouble();

  Widget _card(
    int i,
    double page,
    double w,
    double h,
    StageSpec spec,
    double assemble,
  ) {
    final d = i - page;
    // Cards further out start their flight a little later.
    final local = ((assemble * 1.25) - d.abs() * .12).clamp(0.0, 1.0);
    final f = StageMath.frame(d, spec, w, assemble: local);
    final m = Matrix4.identity()
      ..setEntry(3, 2, spec.perspective)
      ..translateByDouble(f.x, -f.rise, f.z, 1)
      ..rotateY(f.turn)
      ..scaleByDouble(f.scale, f.scale, 1, 1);
    final active = i == _index;
    final item = widget.items[i];
    Widget card = SizedBox(
      width: w,
      height: h,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .45),
              blurRadius: 26,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.itemBuilder(context, item, i),
              if (f.dim > .01)
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: f.dim.clamp(0, 1)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    card = active
        ? Semantics(
            button: widget.onOpen != null,
            label: widget.itemLabel(item),
            onTap: widget.onOpen == null ? null : () => widget.onOpen!(item, i),
            child: card,
          )
        : ExcludeSemantics(child: card);
    return Opacity(
      opacity: f.opacity,
      child: Transform(
        alignment: Alignment.center,
        transform: m,
        child: RepaintBoundary(child: card),
      ),
    );
  }

  /// A tap goes to the card under the finger: the middle one opens, a side
  /// one comes to the middle.
  void _tap(Offset p, double stageW, double cardW, StageSpec spec) {
    final page = _page;
    final centre = stageW / 2;
    int? hit;
    var best = double.infinity;
    for (final i in StageMath.visible(page, widget.items.length, spec.reach)) {
      final f = StageMath.frame(i - page, spec, cardW);
      final half = cardW * f.scale * .5;
      final x = centre + f.x;
      if (p.dx >= x - half && p.dx <= x + half) {
        final dist = (i - page).abs();
        if (dist < best) {
          best = dist;
          hit = i;
        }
      }
    }
    if (hit == null) return;
    if (hit == _index) {
      widget.onOpen?.call(widget.items[hit], hit);
    } else {
      _go(hit);
    }
  }
}

/// The thin ellipse under the wall (ref_1's floor ring).
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.cardW, required this.cardH});
  final double cardW;
  final double cardH;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rect = Rect.fromCenter(
      center: c,
      width: size.width * .98,
      height: cardH * 1.18,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .09),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.cardW != cardW || old.cardH != cardH;
}
