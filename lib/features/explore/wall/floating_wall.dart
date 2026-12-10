import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/theme.dart';
import '../faces.dart';
import '../room.dart';

/// How the wall lays its pictures out.
///
/// * organic: three depths, gentle tilt, pictures of different sizes.
/// * grid: one neat grid of equal tiles, in order, no tilt, no depth.
enum WallLayout { organic, grid }

class _Layer {
  const _Layer({
    required this.cell,
    required this.speed,
    required this.size,
    required this.dim,
    required this.chance,
  });
  final double cell;
  final double speed;
  final double size;
  final double dim;
  final double chance;
}

/// An endless wall of pictures. Drag it any way; it keeps drifting a little
/// when you let go, near pictures move more than far ones (except in the
/// grid), and a tap opens one. The pictures repeat to fill the wall. Changing
/// the layout cross-fades.
class FloatingWall extends StatefulWidget {
  const FloatingWall({
    super.key,
    required this.items,
    required this.onOpen,
    this.layout = WallLayout.organic,
  });
  final List<ExploreItem> items;
  final void Function(ExploreItem item, int index) onOpen;
  final WallLayout layout;

  @override
  State<FloatingWall> createState() => _FloatingWallState();
}

class _FloatingWallState extends State<FloatingWall>
    with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  Offset _pos = Offset.zero;
  Offset _vel = Offset.zero;
  Duration _last = Duration.zero;
  bool _touching = false;
  double _idle = 0;
  late WallLayout _from = widget.layout;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void didUpdateWidget(FloatingWall old) {
    super.didUpdateWidget(old);
    if (old.layout != widget.layout) {
      _from = old.layout;
      if (MediaQuery.disableAnimationsOf(context)) {
        _morph.value = 1;
      } else {
        _morph.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _morph.dispose();
    super.dispose();
  }

  void _tick(Duration t) {
    final dt = ((t - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = t;
    if (_touching) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    var v = _vel;
    if (v.distance > 4) {
      v *= math.pow(.04, dt).toDouble();
      _idle = 0;
    } else {
      v = Offset.zero;
      _idle += dt;
    }
    // A slow drift for the first seconds, so the wall feels alive. It stops
    // by itself (and never runs with Reduce Motion).
    final drift = !reduce && _idle < 8 && v == Offset.zero
        ? const Offset(7, 3)
        : Offset.zero;
    if (v == Offset.zero && drift == Offset.zero && _vel == Offset.zero) {
      return;
    }
    _vel = v;
    setState(() => _pos += (v + drift) * dt);
  }

  static int _hash(int a, int b, int l) {
    var h = a * 73856093 ^ b * 19349663 ^ l * 83492791;
    h = (h ^ (h >> 13)) * 1274126177;
    return (h ^ (h >> 16)) & 0x7fffffff;
  }

  List<_Layer> _layers(WallLayout l, double w) {
    switch (l) {
      case WallLayout.grid:
        final cell = w / 3;
        return [
          _Layer(cell: cell, speed: 1, size: cell - 10, dim: 0, chance: 1),
        ];
      case WallLayout.organic:
        return const [
          _Layer(cell: 130, speed: .55, size: 62, dim: .6, chance: .7),
          _Layer(cell: 170, speed: .85, size: 88, dim: .3, chance: .75),
          _Layer(cell: 230, speed: 1.25, size: 124, dim: 0, chance: .65),
        ];
    }
  }

  List<Widget> _tiles(WallLayout layout, double w, double h) {
    final items = widget.items;
    final tiles = <Widget>[];
    final layers = _layers(layout, w);
    final grid = layout == WallLayout.grid;
    for (var li = 0; li < layers.length; li++) {
      final L = layers[li];
      final off = _pos * L.speed;
      final x0 = ((off.dx - 60) / L.cell).floor();
      final x1 = ((off.dx + w + 60) / L.cell).ceil();
      final y0 = ((off.dy - 60) / L.cell).floor();
      final y1 = ((off.dy + h + 60) / L.cell).ceil();
      for (var cy = y0; cy < y1; cy++) {
        for (var cx = x0; cx < x1; cx++) {
          final hv = _hash(cx, cy, li);
          if (!grid && (hv % 100) / 100 > L.chance) continue;
          final r1 = ((hv >> 3) % 1000) / 1000;
          final r2 = ((hv >> 11) % 1000) / 1000;
          final r3 = ((hv >> 19) % 1000) / 1000;
          final jit = grid ? 0.0 : .28;
          final rot = grid ? 0.0 : .09 * (r3 - .5) * 2;
          final size = grid ? L.size : L.size * .85 + r3 * .35;
          final px = (cx + .5 + (r1 - .5) * jit * 2) * L.cell - off.dx;
          final py = (cy + .5 + (r2 - .5) * jit * 2) * L.cell - off.dy;
          final index = grid
              ? ((cy * 3 + cx) % items.length + items.length) % items.length
              : hv % items.length;
          final it = items[index];
          final tw = size;
          final th = grid ? size : size * (1.12 + (r2 - .5) * .3);
          tiles.add(
            Positioned(
              key: ValueKey('${layout.index}:$li:$cx:$cy'),
              left: px - tw / 2,
              top: py - th / 2,
              width: tw,
              height: th,
              child: Transform.rotate(
                angle: rot,
                child: GestureDetector(
                  onTap: () => widget.onOpen(it, index),
                  child: Semantics(
                    button: true,
                    label: it.title,
                    child: RepaintBoundary(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(grid ? 14 : 18),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ItemFace(item: it, face: Face.poster),
                            if (L.dim > 0)
                              IgnorePointer(
                                child: ColoredBox(
                                  color: Colors.black.withValues(alpha: L.dim),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
      }
    }
    return tiles;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) {
            _touching = true;
            _vel = Offset.zero;
          },
          onPanUpdate: (d) => setState(() {
            _pos -= d.delta;
            _idle = 0;
          }),
          onPanEnd: (d) {
            _touching = false;
            _vel = -d.velocity.pixelsPerSecond * .9;
          },
          onPanCancel: () => _touching = false,
          child: AnimatedBuilder(
            animation: _morph,
            builder: (context, _) {
              final mm = Curves.easeOutCubic.transform(_morph.value);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (mm < 1 && _from != widget.layout)
                    Opacity(
                      opacity: 1 - mm,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: _tiles(_from, w, h),
                      ),
                    ),
                  Opacity(
                    opacity: _from == widget.layout ? 1 : mm,
                    child: Transform.scale(
                      scale: _from == widget.layout ? 1 : .96 + .04 * mm,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: _tiles(widget.layout, w, h),
                      ),
                    ),
                  ),
                  // The edges melt into the page: no hard cut at the top or
                  // the bottom of the wall.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 56,
                    child: IgnorePointer(child: _fade(top: true)),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 56,
                    child: IgnorePointer(child: _fade(top: false)),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _fade({required bool top}) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: top ? Alignment.topCenter : Alignment.bottomCenter,
        end: top ? Alignment.bottomCenter : Alignment.topCenter,
        colors: [Ptg.room, Ptg.room.withValues(alpha: 0)],
      ),
    ),
  );
}

/// A three-way switch with a sliding highlight.
class WallControls extends StatelessWidget {
  const WallControls({super.key, required this.layout, required this.onLayout});
  final WallLayout layout;
  final void Function(WallLayout) onLayout;

  static const _icons = {
    WallLayout.organic: Icons.bubble_chart_rounded,
    WallLayout.grid: Icons.grid_view_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final i = WallLayout.values.indexOf(layout);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white12),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(
              -1.0 + 2 * i / (WallLayout.values.length - 1),
              0,
            ),
            child: FractionallySizedBox(
              widthFactor: 1 / WallLayout.values.length,
              heightFactor: 1,
              child: Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Ptg.orange,
                  borderRadius: BorderRadius.circular(21),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (final l in WallLayout.values)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: layout == l,
                      label: '${l.name} layout',
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onLayout(l),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              _icons[l],
                              size: 16,
                              color: layout == l ? Ptg.navy : Colors.white70,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                l.name.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PtgText.body(
                                  10.5,
                                  weight: 900,
                                  color: layout == l
                                      ? Ptg.navy
                                      : Colors.white70,
                                ).copyWith(letterSpacing: 1.1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
