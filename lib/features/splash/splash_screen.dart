import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/pip.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../shell/app_shell.dart';

/// Splash: Pip drops in, lands with squash, ripples spread, the wordmark
/// assembles letter by letter, and the five brand words light up in turn.
/// Moment of change: app cold start. Job: brand personality + "we're loading".
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.next});

  /// Override the destination (used by tests / future auth gate).
  final WidgetBuilder? next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  final _pip = PipController();
  bool _landed = false;
  bool _left = false;

  static const _brandWords = [
    ('Learn', Ptg.orange),
    ('Assess', Ptg.tealLight),
    ('Understand', Colors.white),
    ('Improve', Color(0xFFB8BED6)),
    ('Achieve', Color(0xFFFFD9A0)),
  ];

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    _c.addListener(_onTick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    });
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 450), _go);
      }
    });
  }

  void _onTick() {
    final v = _c.value;
    if (!_landed && v >= .30) {
      _landed = true;
      _pip.hop();
      Haptics.press();
    }
    if (v >= .40 && _pip.mood == PipMood.idle) _pip.mood = PipMood.hello;
    if (v >= .86 && _pip.mood == PipMood.hello) _pip.mood = PipMood.happy;
  }

  void _go() {
    if (!mounted || _left) return;
    _left = true;
    final size = MediaQuery.sizeOf(context);
    Navigator.of(context).pushReplacement(
      CircleRevealRoute(
        origin: Offset(size.width / 2, size.height * .42),
        builder: widget.next ?? (_) => const AppGate(),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    _pip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pipSize = math.min(size.width * .56, 240.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Ptg.navyDeep,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_c.value > .45) _go();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Ptg.navyDeep, Ptg.navy, Color(0xFF0D3552)],
                    stops: [0, .55, 1],
                  ),
                ),
              ),
              const StarField(),
              // Glow + ripples behind Pip.
              AnimatedBuilder(
                animation: _c,
                builder: (_, _) => CustomPaint(
                  painter: _RipplePainter(
                    t: _c.value,
                    center: Offset(size.width / 2, size.height * .40),
                  ),
                  size: Size.infinite,
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 5),
                    // Pip drops in with a bounce.
                    AnimatedBuilder(
                      animation: _c,
                      builder: (_, child) {
                        final p = Interval(
                          .04,
                          .32,
                          curve: Curves.easeIn,
                        ).transform(_c.value);
                        final y = (1 - p) * -size.height * .62;
                        return Opacity(
                          opacity: (p * 6).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, y),
                            child: child,
                          ),
                        );
                      },
                      child: Pip(controller: _pip, size: pipSize),
                    ),
                    const SizedBox(height: 18),
                    _Wordmark(animation: _c),
                    const SizedBox(height: 16),
                    _Tagline(animation: _c, words: _brandWords),
                    const Spacer(flex: 4),
                    Stagger(
                      animation: _c,
                      start: .80,
                      end: 1,
                      dy: 8,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 28),
                        child: Text(
                          'Getting things ready…',
                          style: PtgText.body(
                            13,
                            color: Colors.white.withValues(alpha: .5),
                            weight: 700,
                            spacing: .4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    const main = 'PTGLOBAL';
    const edu = 'EDU';
    final letters = main.length + edu.length;
    Widget letter(String ch, int i, Color color) {
      final s = .42 + i * .022;
      return Stagger(
        animation: animation,
        start: s,
        end: s + .14,
        dy: 26,
        child: Text(
          ch,
          style: PtgText.display(34, color: color, weight: 700, spacing: .5),
        ),
      );
    }

    return Semantics(
      label: 'PTGLOBALEDU.com',
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < main.length; i++)
                letter(main[i], i, Colors.white),
              for (var i = 0; i < edu.length; i++)
                letter(edu[i], main.length + i, Ptg.tealLight),
              Stagger(
                animation: animation,
                start: .42 + letters * .022,
                end: .42 + letters * .022 + .16,
                dy: 10,
                child: Container(
                  margin: const EdgeInsets.only(left: 6, top: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Ptg.orange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '.com',
                    style: PtgText.display(14, color: Ptg.navy, weight: 700),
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

class _Tagline extends StatelessWidget {
  const _Tagline({required this.animation, required this.words});
  final Animation<double> animation;
  final List<(String, Color)> words;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        for (var i = 0; i < words.length; i++)
          Stagger(
            animation: animation,
            start: .66 + i * .045,
            end: .66 + i * .045 + .14,
            dy: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: words[i].$2,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  words[i].$1,
                  style: PtgText.body(
                    14.5,
                    color: Colors.white.withValues(alpha: .9),
                    weight: 700,
                    spacing: .2,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({required this.t, required this.center});
  final double t;
  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    // Breathing teal glow.
    final glowIn = Interval(.05, .45, curve: Curves.easeOut).transform(t);
    final breathe = 1 + math.sin(t * math.pi * 6) * .03;
    final r = size.width * .75 * breathe;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Ptg.teal.withValues(alpha: .34 * glowIn),
            Ptg.teal.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    // Landing ripples.
    for (var i = 0; i < 3; i++) {
      final s = .30 + i * .07;
      final p = ((t - s) / .32).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final e = Curves.easeOutCubic.transform(p);
      canvas.drawCircle(
        center.translate(0, size.height * .09),
        40 + e * size.width * .8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - e) + .5
          ..color = (i == 1 ? Ptg.orange : Ptg.tealLight).withValues(
            alpha: (1 - e) * .55,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) => old.t != t;
}
