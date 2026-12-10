import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../caption.dart';
import '../faces.dart';
import '../fx/sound.dart';
import '../room.dart';
import '../stage/curved_stage.dart';
import '../stage/stage_math.dart';

/// Books standing on a shelf. Tap the middle one to pull it out and look;
/// then PUT IT BACK, or OPEN BOOK (ref_4's "put it back").
class ShelfRoom extends ConsumerStatefulWidget {
  const ShelfRoom({super.key, required this.room, required this.onIndex});
  final RoomDef room;
  final void Function(int) onIndex;

  @override
  ConsumerState<ShelfRoom> createState() => _ShelfRoomState();
}

class _ShelfRoomState extends ConsumerState<ShelfRoom> {
  final _pages = PageController();
  int _i = 0;
  bool _pulled = false;

  static const _spec = StageSpec(
    step: .26,
    depth: 1.0,
    perspective: .0012,
    cardAspect: .68,
    viewport: .42,
    reach: 3,
    shrink: .05,
    dim: .7,
    turn: .45,
    focus: .08,
    lift: 26,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    final n = widget.room.items.length;
    final to = i.clamp(0, n - 1);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(
        to,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _pull() {
    ref.sfx(Sfx.pop);
    Haptics.press();
    setState(() => _pulled = true);
  }

  void _putBack() {
    ref.sfx(Sfx.thud);
    Haptics.tap();
    setState(() => _pulled = false);
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final it = room.items[_i.clamp(0, room.items.length - 1)];
    final n = room.items.length;
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Positioned.fill(
                child: CustomPaint(
                  painter: _ShelfPainter(viewport: 0.42, aspect: 0.68),
                ),
              ),
              for (final top in [true, false])
                Positioned(
                  left: 0,
                  right: 0,
                  top: top ? 0 : null,
                  bottom: top ? null : 0,
                  height: 48,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: top
                              ? Alignment.topCenter
                              : Alignment.bottomCenter,
                          end: top
                              ? Alignment.bottomCenter
                              : Alignment.topCenter,
                          colors: [Ptg.room, Ptg.room.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 260),
                opacity: _pulled ? .25 : 1,
                child: IgnorePointer(
                  ignoring: _pulled,
                  child: CurvedStage<ExploreItem>(
                    items: room.items,
                    controller: _pages,
                    label: room.label,
                    itemLabel: (e) => '${e.title}. ${e.meta}',
                    spec: _spec,
                    radius: 10,
                    onSettle: (k) {
                      setState(() => _i = k);
                      widget.onIndex(k);
                      Haptics.tap();
                      ref.sfx(Sfx.tick);
                    },
                    onOpen: (_, _) => _pull(),
                    itemBuilder: (_, e, _) =>
                        ItemFace(item: e, face: Face.book),
                  ),
                ),
              ),
              // The pulled-out book: big, in front, lit.
              IgnorePointer(
                ignoring: !_pulled,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  scale: _pulled ? 1 : .6,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 260),
                    opacity: _pulled ? 1 : 0,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(70, 14, 70, 14),
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: .68,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .6),
                                  blurRadius: 40,
                                  offset: const Offset(0, 24),
                                ),
                              ],
                            ),
                            child: ItemFace(item: it, face: Face.book),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Caption(
          item: it,
          index: _i,
          count: n,
          noteSuffix: '  BOOKS FOUND',
          onMore: room.onMore,
          moreLabel: room.moreLabel,
          ctaLabel: 'Pull it out',
          onOpen: _pull,
          onPrev: _i > 0 ? () => _go(_i - 1) : null,
          onNext: _i < n - 1 ? () => _go(_i + 1) : null,
          controls: _pulled
              ? Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _putBack,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                          minimumSize: const Size(0, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: Text(
                          'PUT IT BACK',
                          style: PtgText.body(
                            13,
                            weight: 900,
                            color: Colors.white,
                          ).copyWith(letterSpacing: 1.2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PillCta(
                        label: it.cta,
                        onTap: () {
                          ref.sfx(Sfx.open);
                          room.onOpen(it);
                        },
                      ),
                    ),
                  ],
                )
              : null,
        ),
      ],
    );
  }
}

/// Wooden shelf boards and a warm pool of light, drawn once. The board sits
/// exactly where the books stand.
class _ShelfPainter extends CustomPainter {
  const _ShelfPainter({required this.viewport, required this.aspect});
  final double viewport;
  final double aspect;

  @override
  void paint(Canvas canvas, Size size) {
    var cardW = size.width * viewport;
    final maxH = size.height * .9;
    if (cardW / aspect > maxH) cardW = maxH * aspect;
    final cardH = cardW / aspect;
    final y = size.height / 2 + cardH / 2 - 4;
    // A warm pool of light behind the books.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(0, (y - size.height / 2) / size.height * 2 - .5),
          radius: .85,
          colors: [
            const Color(0xFFB8761F).withValues(alpha: .24),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
    // The board the books stand on, with a lit front edge.
    canvas.drawRect(
      Rect.fromLTWH(-10, y, size.width + 20, 26),
      Paint()..color = const Color(0xFF2A1B10),
    );
    canvas.drawRect(
      Rect.fromLTWH(-10, y, size.width + 20, 2),
      Paint()..color = const Color(0xFF7A4F2B),
    );
    // Its shadow on the wall below.
    canvas.drawRect(
      Rect.fromLTWH(-10, y + 26, size.width + 20, 34),
      Paint()..color = Colors.black.withValues(alpha: .3),
    );
  }

  @override
  bool shouldRepaint(_ShelfPainter old) =>
      old.viewport != viewport || old.aspect != aspect;
}
