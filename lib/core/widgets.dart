import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Haptics wrapper so feedback is consistent and easy to mute later.
class Haptics {
  Haptics._();
  static void tap() => HapticFeedback.selectionClick();
  static void press() => HapticFeedback.lightImpact();
  static void success() => HapticFeedback.mediumImpact();
  static void error() => HapticFeedback.heavyImpact();
}

/// Tactile "3D" button: a face that sinks into its own shadow when pressed.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Ptg.orange,
    this.shadowColor = Ptg.orangeDark,
    this.textColor = Ptg.navy,
    this.loading = false,
    this.icon,
    this.height = 58,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color shadowColor;
  final Color textColor;
  final bool loading;
  final IconData? icon;
  final double height;
  final bool outlined;

  /// White, outlined secondary style.
  const ChunkyButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 58,
  }) : color = Ptg.white,
       shadowColor = Ptg.line,
       textColor = Ptg.navy,
       loading = false,
       outlined = true;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;
  static const _depth = 5.0;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final face = enabled ? widget.color : const Color(0xFFE6E8EE);
    final edge = enabled ? widget.shadowColor : const Color(0xFFCDD1DB);
    final fg = enabled ? widget.textColor : const Color(0xFF9AA0B4);
    final pressed = _down && _enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: _enabled
            ? () {
                Haptics.press();
                widget.onPressed!();
              }
            : null,
        child: SizedBox(
          height: widget.height + _depth,
          child: Stack(
            children: [
              Positioned.fill(
                top: _depth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: edge,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                curve: Curves.easeOut,
                left: 0,
                right: 0,
                top: pressed ? _depth : 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: face,
                    borderRadius: BorderRadius.circular(20),
                    border: widget.outlined
                        ? Border.all(color: Ptg.line, width: 2)
                        : null,
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: Ptg.fast,
                      child: widget.loading
                          ? SizedBox(
                              key: const ValueKey('l'),
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 3.2,
                                strokeCap: StrokeCap.round,
                                color: fg,
                              ),
                            )
                          : Padding(
                              key: const ValueKey('t'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.icon != null) ...[
                                    Icon(widget.icon, color: fg, size: 22),
                                    const SizedBox(width: 8),
                                  ],
                                  Flexible(
                                    child: Text(
                                      widget.label.toUpperCase(),
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: PtgText.display(
                                        widget.label.length > 30
                                            ? 13.5
                                            : widget.label.length > 22
                                            ? 15
                                            : 17,
                                        color: fg,
                                        weight: 700,
                                        spacing: widget.label.length > 22
                                            ? .6
                                            : 1.1,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Press-to-scale wrapper for cards and tappable surfaces.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = .96,
  });
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => MergeSemantics(
    // A screen reader reads the card's texts as one button.
    child: Semantics(
      button: widget.onTap != null,
      enabled: widget.onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                Haptics.tap();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// Duolingo-style segmented progress with a smoothly filling active segment.
class SegmentedProgress extends StatelessWidget {
  const SegmentedProgress({
    super.key,
    required this.count,
    required this.value,
    this.height = 10,
    this.trackColor = const Color(0x1A14213D),
    this.animate = false,
  });

  final int count;

  /// Smoothly animate changes of [value] (quiz/levels). Off for scroll-driven use.
  final bool animate;

  /// Fractional position: 0 = first segment empty, `count` = all full.
  final double value;
  final double height;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    if (!animate) return _row(value);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: Ptg.base,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => _row(v),
    );
  }

  Widget _row(double value) {
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(height),
              child: Stack(
                children: [
                  Container(height: height, color: trackColor),
                  FractionallySizedBox(
                    widthFactor: (value - i).clamp(0.0, 1.0),
                    child: Container(
                      height: height,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Ptg.orangeLight, Ptg.orange],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Twinkling stars + drifting orbs. Stops painting when reduce-motion is on.
class StarField extends StatefulWidget {
  const StarField({super.key, this.count = 46, this.color = Colors.white});
  final int count;
  final Color color;

  @override
  State<StarField> createState() => _StarFieldState();
}

class _StarFieldState extends State<StarField>
    with SingleTickerProviderStateMixin {
  late final Ticker _t;
  final _time = ValueNotifier<double>(0);
  late final List<_Star> _stars;

  @override
  void initState() {
    super.initState();
    final r = math.Random(21);
    _stars = List.generate(
      widget.count,
      (_) => _Star(
        r.nextDouble(),
        r.nextDouble(),
        .6 + r.nextDouble() * 1.9,
        r.nextDouble() * 6.28,
        .5 + r.nextDouble() * 1.6,
      ),
    );
    _t = createTicker((d) => _time.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _t.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _StarPainter(_stars, _time, widget.color),
      size: Size.infinite,
    ),
  );
}

class _Star {
  _Star(this.x, this.y, this.r, this.phase, this.speed);
  final double x, y, r, phase, speed;
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.stars, this.time, this.color) : super(repaint: time);
  final List<_Star> stars;
  final ValueNotifier<double> time;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    for (final s in stars) {
      final a = (.25 + .75 * (.5 + .5 * math.sin(t * s.speed + s.phase)));
      final drift = math.sin(t * .2 + s.phase) * 6;
      canvas.drawCircle(
        Offset(
          s.x * size.width + drift,
          s.y * size.height - (t * 3 * s.speed) % size.height * 0 + drift * .5,
        ),
        s.r,
        Paint()..color = color.withValues(alpha: a * .8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => false;
}

/// One-shot confetti burst from a point. Call [ConfettiBurstState.fire].
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key});
  @override
  State<ConfettiBurst> createState() => ConfettiBurstState();
}

class ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late List<_Bit> _bits = const [];
  Offset _origin = const Offset(.5, .4);

  void fire({Offset origin = const Offset(.5, .4)}) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final r = math.Random();
    const colors = [
      Ptg.orange,
      Ptg.teal,
      Ptg.navy,
      Ptg.gold,
      Ptg.tealLight,
      Colors.white,
    ];
    _origin = origin;
    _bits = List.generate(70, (_) {
      final a = -math.pi / 2 + (r.nextDouble() - .5) * math.pi * 1.25;
      final v = 380 + r.nextDouble() * 520;
      return _Bit(
        Offset(math.cos(a) * v, math.sin(a) * v),
        colors[r.nextInt(colors.length)],
        4 + r.nextDouble() * 6,
        r.nextDouble() * 6.28,
        (r.nextDouble() - .5) * 14,
        r.nextBool(),
      );
    });
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _ConfettiPainter(_c, () => _bits, () => _origin),
      size: Size.infinite,
    ),
  );
}

class _Bit {
  _Bit(this.v, this.color, this.size, this.rot, this.spin, this.round);
  final Offset v;
  final Color color;
  final double size, rot, spin;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.c, this.bits, this.origin) : super(repaint: c);
  final AnimationController c;
  final List<_Bit> Function() bits;
  final Offset Function() origin;

  @override
  void paint(Canvas canvas, Size size) {
    if (!c.isAnimating) return;
    final t = c.value * 1.7; // seconds
    final o = Offset(origin().dx * size.width, origin().dy * size.height);
    final fade = (1 - ((c.value - .65) / .35).clamp(0.0, 1.0));
    for (final b in bits()) {
      final drag = math.exp(-t * 1.9);
      final x = o.dx + b.v.dx * (1 - drag) / 1.9;
      final y = o.dy + b.v.dy * (1 - drag) / 1.9 + 520 * t * t * .5;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.rot + b.spin * t);
      canvas.scale(1, math.cos(t * 9 + b.rot).abs().clamp(.25, 1.0));
      final p = Paint()..color = b.color.withValues(alpha: fade);
      if (b.round) {
        canvas.drawCircle(Offset.zero, b.size / 2, p);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: b.size * 1.5,
              height: b.size * .8,
            ),
            const Radius.circular(1.5),
          ),
          p,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}

/// Circular reveal route: the next screen grows out of [origin] (global).
class CircleRevealRoute<T> extends PageRouteBuilder<T> {
  CircleRevealRoute({required WidgetBuilder builder, required this.origin})
    : super(
        transitionDuration: const Duration(milliseconds: 780),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (c, _, _) => builder(c),
        transitionsBuilder: (c, anim, sec, child) {
          if (MediaQuery.maybeDisableAnimationsOf(c) ?? false) {
            return FadeTransition(opacity: anim, child: child);
          }
          return AnimatedBuilder(
            animation: anim,
            child: child,
            builder: (_, ch) => ClipPath(
              clipper: _CircleClipper(
                origin,
                Curves.easeInOutCubic.transform(anim.value),
              ),
              child: ch,
            ),
          );
        },
      );

  final Offset origin;
}

class _CircleClipper extends CustomClipper<Path> {
  _CircleClipper(this.origin, this.t);
  final Offset origin;
  final double t;

  @override
  Path getClip(Size size) {
    final far = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map((p) => (p - origin).distance).reduce(math.max);
    return Path()
      ..addOval(Rect.fromCircle(center: origin, radius: far * t + 0.01));
  }

  @override
  bool shouldReclip(covariant _CircleClipper old) =>
      old.t != t || old.origin != origin;
}

/// Soft-fade + slide-up route used for forward navigation.
class FadeUpRoute<T> extends PageRouteBuilder<T> {
  FadeUpRoute({required WidgetBuilder builder})
    : super(
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (c, _, _) => builder(c),
        transitionsBuilder: (c, anim, sec, child) {
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, .04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// Staggered entrance: fades and slides a child up inside [parent]'s interval.
class Stagger extends StatelessWidget {
  const Stagger({
    super.key,
    required this.animation,
    required this.start,
    this.end,
    required this.child,
    this.dy = 22,
  });
  final Animation<double> animation;
  final double start;
  final double? end;
  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(
      parent: animation,
      curve: Interval(
        start,
        (end ?? start + .35).clamp(0, 1),
        curve: Curves.easeOutCubic,
      ),
    );
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, ch) => Opacity(
        opacity: a.value,
        child: Transform.translate(
          offset: Offset(0, (1 - a.value) * dy),
          child: ch,
        ),
      ),
    );
  }
}

/// Used by painters that need a blur-free soft glow.
Paint glowPaint(Color c, double radius) => Paint()
  ..color = c
  ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, radius);

/// The bar at the foot of a screen when the main action is not for this person
/// (e.g. contests are for students): a calm note instead of a dead button.
class BottomNote extends StatelessWidget {
  const BottomNote(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.fromLTRB(
      22,
      14,
      22,
      14 + MediaQuery.paddingOf(context).bottom,
    ),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: Ptg.line, width: 1.5)),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, color: Ptg.tealDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: PtgText.body(14, weight: 800, color: Ptg.navy),
          ),
        ),
      ],
    ),
  );
}
