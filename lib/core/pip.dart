import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'theme.dart';

/// Emotional state of Pip, the PTGLOBALEDU mascot.
enum PipMood {
  idle,
  hello, // waves
  happy,
  cheer, // arms up, hopping, sparkles
  thinking,
  sad,
  shy, // covers eyes (password field)
  peek, // covers eyes but peeks (password visible)
}

/// Drives a [Pip]. Set [mood] / [look] from app state; Pip animates toward it
/// with springs (overshoot, anticipation, follow-through), so any change is
/// interruptible and alive.
class PipController extends ChangeNotifier {
  PipMood _mood = PipMood.idle;
  Offset _look = Offset.zero;
  bool _lookActive = false;
  int _hopTick = 0;

  PipMood get mood => _mood;
  Offset get look => _look;
  bool get lookActive => _lookActive;
  int get hopTick => _hopTick;

  set mood(PipMood value) {
    if (_mood == value) return;
    _mood = value;
    notifyListeners();
  }

  /// Look direction in -1..1 on both axes. Pass null to let Pip wander.
  void lookAt(Offset? value) {
    _lookActive = value != null;
    _look = value ?? Offset.zero;
  }

  /// A single excited hop (anticipation squash, launch, landing squash).
  void hop() {
    _hopTick++;
    notifyListeners();
  }
}

/// Damped harmonic oscillator, semi-implicit Euler.
class _Spring {
  _Spring(this.value, {this.k = 240, this.d = 17});
  double value;
  double vel = 0;
  double k, d;

  void step(double target, double dt) {
    // Two sub-steps keep it stable on slow frames.
    final h = dt / 2;
    for (var i = 0; i < 2; i++) {
      final a = k * (target - value) - d * vel;
      vel += a * h;
      value += vel * h;
    }
  }
}

class _Pose {
  double smile = .35; // -1 sad .. 1 big smile
  double open = 0; // mouth open
  double happyEyes = 0; // ^ ^ eyes
  double brow = 0; // -1 worried .. 1 raised
  double blush = .2;
  double tilt = 0;
  double cover = 0; // hands over eyes
  double armsUp = 0;
  double wave = 0;
  double sparkle = 0;
  double droop = 0;
  double question = 0; // floating ? (thinking)

  static _Pose target(PipMood m) {
    final p = _Pose();
    switch (m) {
      case PipMood.idle:
        break;
      case PipMood.hello:
        p
          ..smile = .9
          ..open = .35
          ..blush = .5
          ..wave = 1;
      case PipMood.happy:
        p
          ..smile = 1
          ..open = .55
          ..happyEyes = 1
          ..blush = .7
          ..sparkle = .4;
      case PipMood.cheer:
        p
          ..smile = 1
          ..open = 1
          ..happyEyes = 1
          ..blush = .8
          ..armsUp = 1
          ..sparkle = 1;
      case PipMood.thinking:
        p
          ..smile = -.05
          ..brow = .8
          ..tilt = .1
          ..blush = .1
          ..question = 1;
      case PipMood.sad:
        p
          ..smile = -1
          ..brow = -1
          ..blush = 0
          ..droop = 1
          ..tilt = -.05;
      case PipMood.shy:
        p
          ..smile = .4
          ..cover = 1
          ..blush = .85;
      case PipMood.peek:
        p
          ..smile = .6
          ..cover = .62
          ..blush = .85;
    }
    return p;
  }
}

class Pip extends StatefulWidget {
  const Pip({
    super.key,
    required this.controller,
    this.size = 220,
    this.animate = true,
  });

  final PipController controller;
  final double size;
  final bool animate;

  @override
  State<Pip> createState() => _PipState();
}

class _PipState extends State<Pip> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _cur = _Pose();
  late _Pose _tgt = _Pose.target(widget.controller.mood);
  Duration _last = Duration.zero;
  double _time = 0;

  // Springs (overshoot / follow-through).
  final _tilt = _Spring(0, k: 150, d: 11);
  final _cover = _Spring(0, k: 260, d: 19);
  final _arms = _Spring(0, k: 190, d: 12);
  final _wave = _Spring(0, k: 200, d: 14);
  final _squash = _Spring(0, k: 330, d: 13);

  double _blink = 0;
  double _nextBlinkAt = 2.2;
  double _blinkT = -1;
  double _hop = 0; // vertical offset (px, negative = up)
  double _hopV = 0;
  double _anticip = 0;
  int _seenHop = 0;
  double _cheerNext = 0;
  double _wanderNext = 1.5;
  double _wTx = 0, _wTy = 0;
  double _lx = 0, _ly = 0;
  final _rng = math.Random(7);
  bool _reduce = false;

  @override
  void initState() {
    super.initState();
    _snap();
    widget.controller.addListener(_onController);
    _ticker = createTicker(_tick)..start();
  }

  void _snap() {
    final t = _tgt;
    _cur
      ..smile = t.smile
      ..open = t.open
      ..happyEyes = t.happyEyes
      ..brow = t.brow
      ..blush = t.blush
      ..sparkle = t.sparkle
      ..question = t.question
      ..droop = t.droop;
    _tilt.value = t.tilt;
    _cover.value = t.cover;
    _arms.value = t.armsUp;
    _wave.value = t.wave;
  }

  void _onController() {
    _tgt = _Pose.target(widget.controller.mood);
    if (widget.controller.hopTick != _seenHop) {
      _seenHop = widget.controller.hopTick;
      _anticip = .085; // crouch first, then launch
    }
  }

  @override
  void didUpdateWidget(Pip old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onController);
      widget.controller.addListener(_onController);
      _tgt = _Pose.target(widget.controller.mood);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  double _approach(double cur, double tgt, double dt, double speed) =>
      cur + (tgt - cur) * (1 - math.exp(-dt * speed));

  void _tick(Duration now) {
    var dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > .1) dt = 1 / 60;
    _time += dt;
    final c = _cur, t = _tgt;
    const s = 11.0;
    c
      ..smile = _approach(c.smile, t.smile, dt, s)
      ..open = _approach(c.open, t.open, dt, 14)
      ..happyEyes = _approach(c.happyEyes, t.happyEyes, dt, 16)
      ..brow = _approach(c.brow, t.brow, dt, s)
      ..blush = _approach(c.blush, t.blush, dt, 6)
      ..sparkle = _approach(c.sparkle, t.sparkle, dt, 5)
      ..question = _approach(c.question, t.question, dt, 7)
      ..droop = _approach(c.droop, t.droop, dt, 7);
    _tilt.step(t.tilt, dt);
    _cover.step(t.cover, dt);
    _arms.step(t.armsUp, dt);
    _wave.step(t.wave, dt);

    // Look: explicit target or lazy wandering.
    final ctl = widget.controller;
    double lx, ly;
    if (ctl.lookActive) {
      lx = ctl.look.dx;
      ly = ctl.look.dy;
    } else {
      if (_time > _wanderNext) {
        _wanderNext = _time + 1.4 + _rng.nextDouble() * 2.2;
        final away = _rng.nextDouble() < .35;
        _wTx = away ? 0 : (_rng.nextDouble() * 2 - 1) * .55;
        _wTy = away ? 0 : (_rng.nextDouble() * 2 - 1) * .3;
      }
      lx = _wTx;
      ly = _wTy;
    }
    if (t.cover > .5) {
      lx = 0;
      ly = 0;
    }
    // Eyes saccade a touch faster than the head moves.
    _lx = _approach(_lx, lx, dt, 16);
    _ly = _approach(_ly, ly, dt, 16);

    // Blink.
    if (_blinkT < 0 && _time > _nextBlinkAt) {
      _blinkT = 0;
      _nextBlinkAt = _time + 2.0 + _rng.nextDouble() * 3.2;
      // Occasional double-blink feels alive.
      if (_rng.nextDouble() < .18) _nextBlinkAt = _time + .35;
    }
    if (_blinkT >= 0) {
      _blinkT += dt / .15;
      _blink = math.sin(_blinkT.clamp(0, 1) * math.pi);
      if (_blinkT >= 1) {
        _blinkT = -1;
        _blink = 0;
      }
    }

    // Hop: anticipation -> launch -> flight -> landing squash.
    final grounded = _hop >= 0 && _hopV >= 0;
    if (_anticip > 0) {
      _anticip -= dt;
      if (_anticip <= 0) {
        _hopV = -340;
        _squash.vel -= 4.5; // stretch on launch
      }
    } else if (t.armsUp > .5 && grounded) {
      if (_time > _cheerNext) {
        _cheerNext = _time + .62;
        _hopV = -270;
        _squash.vel -= 3;
      }
    }
    final wasAir = !grounded;
    _hopV += 1500 * dt;
    _hop += _hopV * dt;
    if (_hop >= 0) {
      if (wasAir && _hopV > 80) {
        _squash.vel += _hopV * .018; // landing impact
      }
      _hop = 0;
      _hopV = 0;
    }
    final airborne = _hop < -6;
    final sqTarget = _anticip > 0 ? .2 : (airborne ? -.05 : 0.0);
    _squash.step(sqTarget, dt);

    _repaint.value++;
  }

  @override
  Widget build(BuildContext context) {
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final w = widget.size;
    return Semantics(
      label: 'Pip, the PTGLOBALEDU owl mascot',
      image: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(w, w * 260 / 240),
          painter: _PipPainter(this),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Owl art (matches the learning-process video mascot): navy body, cream belly
// with feather scallops, orange-ring glasses, orange beak, graduation cap with
// tassel, leaf-shaped wings, orange feet. Shading uses blurs, so the static
// parts (body, cap) are baked once into images; face, wings and tassel are
// drawn live.
// ---------------------------------------------------------------------------

const _owlOrange = Color(0xFFFBA21B);
const _owlOrangeLight = Color(0xFFFFC456);
const _owlOrangeDark = Color(0xFFD9810A);
const _cream = Color(0xFFF7F1DD);
const _creamDeep = Color(0xFFE6DCBC);
const _scallop = Color(0xFFD6CA9C);
const _navyLit = Color(0xFF223670);
const _navyMid = Color(0xFF172750);
const _navyDark = Color(0xFF0E1731);
const _rim = Color(0xFF3A52A0);

class _Sprites {
  _Sprites._();
  static ui.Image? body;
  static ui.Image? cap;
  static bool _failed = false;
  static const scale = 3.0;

  static bool get ready => body != null && cap != null;

  static void ensure() {
    if (ready || _failed) return;
    try {
      body = _bake(_paintBody);
      cap = _bake(_paintCap);
    } catch (_) {
      _failed = true;
      body = null;
      cap = null;
    }
  }

  static ui.Image _bake(void Function(Canvas) draw) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.scale(scale);
    draw(c);
    final pic = rec.endRecording();
    final img = pic.toImageSync((240 * scale).round(), (260 * scale).round());
    pic.dispose();
    return img;
  }

  /// Egg: head and body are one shape, like the video character.
  static final bodyPath = Path()
    ..moveTo(120, 56)
    ..cubicTo(168, 56, 190, 98, 190, 152)
    ..cubicTo(190, 204, 162, 238, 120, 238)
    ..cubicTo(78, 238, 50, 204, 50, 152)
    ..cubicTo(50, 98, 72, 56, 120, 56)
    ..close();

  static Paint _stroke(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  static void _paintBody(Canvas canvas) {
    // Feet.
    for (final x in [97.0, 143.0]) {
      final r = Rect.fromCenter(center: Offset(x, 240), width: 42, height: 19);
      canvas.drawOval(
        r.shift(const Offset(0, 2)),
        Paint()..color = _owlOrangeDark,
      );
      canvas.drawOval(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_owlOrangeLight, _owlOrange],
          ).createShader(r),
      );
      final toe = _stroke(_owlOrangeDark.withValues(alpha: .55), 1.5);
      canvas.drawLine(Offset(x - 6, 242), Offset(x - 6, 247), toe);
      canvas.drawLine(Offset(x + 6, 242), Offset(x + 6, 247), toe);
    }

    // Body volume (light from top-left).
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(92, 96),
          190,
          const [_navyLit, _navyMid, _navyDark],
          const [0, .55, 1],
        ),
    );
    canvas.save();
    canvas.clipPath(bodyPath);
    // Ambient occlusion at the base and shadow side.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 248), width: 220, height: 60),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(196, 150), width: 40, height: 180),
      Paint()
        ..color = Colors.black.withValues(alpha: .28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    // Rim light on the lit edge.
    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..shader = ui.Gradient.linear(
          const Offset(50, 70),
          const Offset(180, 230),
          [_rim.withValues(alpha: .9), _rim.withValues(alpha: 0)],
          const [0, .6],
        ),
    );
    canvas.restore();

    // Head: a slightly lighter dome so the face reads as separate.
    final head = Rect.fromCenter(
      center: const Offset(120, 106),
      width: 134,
      height: 100,
    );
    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawOval(
      head,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(96, 80),
          100,
          const [Color(0xFF2B4182), Color(0xFF1B2D5E), Color(0xFF14224A)],
          const [0, .55, 1],
        ),
    );
    canvas.drawArc(
      head.deflate(1),
      .35,
      math.pi - .7,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.black.withValues(alpha: .28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.restore();

    // Ear tufts peeking from under the cap.
    for (final left in [true, false]) {
      canvas.save();
      canvas.translate(left ? 74 : 166, 72);
      canvas.rotate(left ? -.5 : .5);
      final tuft = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 12),
        const Radius.circular(6),
      );
      canvas.drawRRect(tuft, Paint()..color = const Color(0xFF2F4A94));
      canvas.restore();
    }

    // Belly.
    final belly = Rect.fromCenter(
      center: const Offset(120, 191),
      width: 92,
      height: 90,
    );
    canvas.drawOval(
      belly.inflate(2.5),
      Paint()..color = Colors.black.withValues(alpha: .18),
    );
    canvas.drawOval(
      belly,
      Paint()
        ..shader = ui.Gradient.linear(
          belly.topCenter,
          belly.bottomCenter,
          const [Color(0xFFFBF7EA), _cream, _creamDeep],
          const [0, .55, 1],
        ),
    );
    // Feather scallops, staggered rows.
    final sc = _stroke(_scallop, 2.3);
    const rows = [
      (172.0, [105.0, 122.0, 139.0]),
      (190.0, [95.0, 112.0, 129.0]),
      (208.0, [106.0, 123.0, 140.0]),
    ];
    for (final (y, xs) in rows) {
      for (final x in xs) {
        canvas.drawPath(
          Path()
            ..moveTo(x - 7.5, y)
            ..quadraticBezierTo(x, y + 8, x + 7.5, y),
          sc,
        );
      }
    }
  }

  static void _paintCap(Canvas canvas) {
    // Shadow the cap casts on the head.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 86), width: 104, height: 15),
      Paint()
        ..color = Colors.black.withValues(alpha: .4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    // Skull part.
    final skull = RRect.fromRectAndCorners(
      const Rect.fromLTRB(82, 54, 158, 90),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );
    canvas.drawRRect(
      skull,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(82, 54),
          const Offset(158, 90),
          const [Color(0xFF1A2A58), Color(0xFF0B1330)],
        ),
    );
    // Cap band.
    canvas.drawPath(
      Path()
        ..moveTo(86, 84)
        ..quadraticBezierTo(120, 96, 154, 84),
      _stroke(const Color(0xFF3A55A8), 3.2),
    );
    // Board: thickness edge then top face.
    final top = Path()
      ..moveTo(120, 25)
      ..lineTo(192, 56)
      ..lineTo(120, 82)
      ..lineTo(48, 56)
      ..close();
    canvas.drawPath(
      top.shift(const Offset(0, 6)),
      Paint()..color = const Color(0xFF080F24),
    );
    canvas.drawPath(
      top,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(48, 30),
          const Offset(192, 80),
          const [Color(0xFF223A78), Color(0xFF14224A), Color(0xFF0E1836)],
          const [0, .5, 1],
        ),
    );
    final edge = _stroke(const Color(0xFF4A66BC).withValues(alpha: .85), 1.6);
    canvas.drawPath(
      Path()
        ..moveTo(49, 57)
        ..lineTo(120, 26)
        ..lineTo(191, 57),
      edge,
    );
    // Button.
    canvas.drawCircle(
      const Offset(120, 55),
      6.4,
      Paint()..color = _owlOrangeDark,
    );
    canvas.drawCircle(
      const Offset(120, 54),
      5.6,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(118, 52), 8, const [
          _owlOrangeLight,
          _owlOrange,
        ]),
    );
  }
}

class _PipPainter extends CustomPainter {
  _PipPainter(this.s) : super(repaint: s._repaint);
  final _PipState s;

  static const _eyeL = Offset(91, 113);
  static const _eyeR = Offset(149, 113);
  static const _eyeR0 = 26.0;

  static TextPainter? _q;
  static TextPainter? _qShadow;

  @override
  void paint(Canvas canvas, Size size) {
    _Sprites.ensure();
    final k = size.width / 240;
    canvas.scale(k);
    final c = s._cur;
    final tm = s._time;
    final reduce = s._reduce;

    final breathe = reduce ? 0.0 : math.sin(tm * 2.3);
    final bob = reduce ? 0.0 : math.sin(tm * 2 * math.pi / 2.7) * 2.2;
    final hop = reduce ? 0.0 : s._hop;
    final sq = s._squash.value + breathe * .011 + c.droop * .05;
    final tilt = s._tilt.value + (reduce ? 0 : math.sin(tm * 1.3) * .012);

    if (c.sparkle > .02 && !reduce) _sparkles(canvas, tm, c.sparkle);

    // Contact shadow: shrinks and softens as the owl leaves the ground.
    final lift = (-hop / 70).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(120, 248),
        width: 128 - lift * 40,
        height: 16 - lift * 5,
      ),
      Paint()
        ..color = Ptg.navy.withValues(alpha: .2 - lift * .1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    canvas.save();
    canvas.translate(120, 244);
    canvas.rotate(tilt);
    canvas.scale(1 + sq * .55, 1 - sq);
    canvas.translate(-120, -244 + bob * .6 + hop + c.droop * 5);

    if (_Sprites.ready) {
      canvas.drawImageRect(
        _Sprites.body!,
        Rect.fromLTWH(0, 0, 240 * _Sprites.scale, 260 * _Sprites.scale),
        const Rect.fromLTWH(0, 0, 240, 260),
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      _fallbackBody(canvas);
    }
    _face(canvas, c);
    _cap(canvas, tm);
    _wings(canvas, c, tm);
    if (c.question > .02) _question(canvas, tm, c.question);
    canvas.restore();
  }

  void _fallbackBody(Canvas canvas) {
    canvas.drawPath(_Sprites.bodyPath, Paint()..color = _navyMid);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 191), width: 92, height: 90),
      Paint()..color = _cream,
    );
  }

  void _face(Canvas canvas, _Pose c) {
    // Cheeks (outside the glasses, lower corners).
    final blush = c.blush.clamp(0.0, 1.0);
    final cheek = Paint()
      ..shader = ui.Gradient.radial(Offset.zero, 15, [
        _owlOrange.withValues(alpha: .1 + blush * .42),
        _owlOrange.withValues(alpha: 0),
      ]);
    for (final x in [66.0, 174.0]) {
      canvas.save();
      canvas.translate(x, 136);
      canvas.scale(1.2, .85);
      canvas.drawCircle(Offset.zero, 15, cheek);
      canvas.restore();
    }

    _eye(canvas, _eyeL, true, c);
    _eye(canvas, _eyeR, false, c);
    canvas.save();
    canvas.translate(0, 9);
    _beak(canvas, c);
    canvas.restore();
  }

  void _eye(Canvas canvas, Offset ec, bool left, _Pose c) {
    const r = _eyeR0;
    final circle = Rect.fromCircle(center: ec, radius: r);
    // Sclera with a soft inner edge.
    canvas.drawCircle(
      ec,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          ec.translate(0, 2),
          r,
          const [Color(0xFFFFFCF0), _cream, Color(0xFFE2D8B6)],
          const [0, .72, 1],
        ),
    );

    final close = math.max(s._blink, s._cover.value.clamp(0.0, 1.0) * .85);
    final open = (1 - c.happyEyes) * (1 - close * .94);

    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    if (open > .03) {
      final look = Offset(s._lx * 7.5, s._ly * 6.5 + c.droop * 4);
      final pc = ec + look;
      canvas.save();
      canvas.translate(pc.dx, pc.dy);
      canvas.scale(1, open);
      canvas.drawCircle(
        Offset.zero,
        12.6,
        Paint()
          ..shader = ui.Gradient.radial(const Offset(-2, -3), 15, const [
            Color(0xFF1C2A52),
            Color(0xFF0C1429),
          ]),
      );
      canvas.drawCircle(
        const Offset(-4.4, -4.6),
        4.3,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        const Offset(4, 4.2),
        1.9,
        Paint()..color = Colors.white.withValues(alpha: .85),
      );
      canvas.restore();
    }
    // Worried lid for sad: outer top corners drop.
    if (c.droop > .05) {
      final d = c.droop.clamp(0.0, 1.0);
      final outerX = left ? ec.dx - r - 2 : ec.dx + r + 2;
      final innerX = left ? ec.dx + r + 2 : ec.dx - r - 2;
      canvas.drawPath(
        Path()
          ..moveTo(outerX, ec.dy - r - 2)
          ..lineTo(innerX, ec.dy - r - 2)
          ..lineTo(innerX, ec.dy - r + 2)
          ..lineTo(outerX, ec.dy - r + 2 + 15 * d)
          ..close(),
        Paint()..color = const Color(0xFF1B2D5E),
      );
    }
    canvas.restore();

    // Happy ^ ^ eyes: thick navy arcs on the cream.
    if (c.happyEyes > .04) {
      canvas.drawArc(
        Rect.fromCenter(center: ec.translate(0, 6), width: 30, height: 24),
        math.pi * 1.08,
        math.pi * .84,
        false,
        Paint()
          ..color = _navyDark.withValues(alpha: c.happyEyes.clamp(0, 1))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
    // Orange glasses ring with a highlight.
    canvas.drawCircle(
      ec,
      r + 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..shader = ui.Gradient.linear(
          ec.translate(0, -r),
          ec.translate(0, r),
          const [_owlOrangeLight, _owlOrange, _owlOrangeDark],
          const [0, .45, 1],
        ),
    );
    canvas.drawArc(
      Rect.fromCircle(center: ec, radius: r + 1),
      math.pi * 1.15,
      math.pi * .35,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .45),
    );
  }

  void _beak(Canvas canvas, _Pose c) {
    final o = (c.open * 5.5).clamp(0.0, 6.0);
    const cx = 120.0;
    if (o > .5) {
      // Lower mandible + dark gap.
      canvas.drawPath(
        Path()
          ..moveTo(cx - 7, 119)
          ..lineTo(cx + 7, 119)
          ..lineTo(cx, 126 + o)
          ..close(),
        Paint()..color = const Color(0xFF7A3500),
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx - 5.5, 120 + o * .5)
          ..lineTo(cx + 5.5, 120 + o * .5)
          ..lineTo(cx, 126 + o)
          ..close(),
        Paint()..color = _owlOrangeDark,
      );
    }
    final upper = Path()
      ..moveTo(cx - 9.5, 106)
      ..quadraticBezierTo(cx, 103, cx + 9.5, 106)
      ..quadraticBezierTo(cx + 5, 117, cx, 124)
      ..quadraticBezierTo(cx - 5, 117, cx - 9.5, 106)
      ..close();
    canvas.drawPath(
      upper.shift(const Offset(0, 1.4)),
      Paint()..color = _owlOrangeDark,
    );
    canvas.drawPath(
      upper,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(cx, 104),
          const Offset(cx, 124),
          const [_owlOrangeLight, _owlOrange],
        ),
    );
    canvas.drawCircle(
      const Offset(cx - 2.4, 108.5),
      1.5,
      Paint()..color = Colors.white.withValues(alpha: .55),
    );
  }

  void _cap(Canvas canvas, double tm) {
    // Cap lags the body slightly (follow-through).
    final lagY = (-s._hopV * .012).clamp(-4.0, 4.0);
    final lagR = (-s._tilt.vel * .02).clamp(-.12, .12);
    canvas.save();
    canvas.translate(120, 62);
    canvas.rotate(lagR);
    canvas.translate(-120, -62 + lagY - 8);
    if (_Sprites.ready) {
      canvas.drawImageRect(
        _Sprites.cap!,
        Rect.fromLTWH(0, 0, 240 * _Sprites.scale, 260 * _Sprites.scale),
        const Rect.fromLTWH(0, 0, 240, 260),
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(120, 25)
          ..lineTo(192, 56)
          ..lineTo(120, 82)
          ..lineTo(48, 56)
          ..close(),
        Paint()..color = _navyMid,
      );
    }
    // Tassel: cord hangs from the right corner, bead swings like a pendulum.
    final swing = s._reduce
        ? 0.0
        : math.sin(tm * 2.2) * 2.6 + (s._hopV * -.006) + s._tilt.vel * -2.0;
    const corner = Offset(186, 58);
    final end = Offset(192 + swing.clamp(-6.0, 6.0), 100);
    final cord = Paint()
      ..color = _owlOrange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(corner, end, cord);
    canvas.drawCircle(end, 5.6, Paint()..color = _owlOrangeDark);
    canvas.drawCircle(
      end.translate(-.5, -.7),
      4.8,
      Paint()
        ..shader = ui.Gradient.radial(end.translate(-1.5, -2), 7, const [
          _owlOrangeLight,
          _owlOrange,
        ]),
    );
    final fringe = Paint()
      ..color = _owlOrangeLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (final dx in [-2.6, 0.0, 2.6]) {
      canvas.drawLine(
        end.translate(dx * .4, 4),
        end.translate(dx + swing * .12, 12),
        fringe,
      );
    }
    canvas.restore();
  }

  /// Leaf-shaped wings that pivot at the shoulders: rest, wave, cheer, cover.
  void _wings(Canvas canvas, _Pose c, double tm) {
    final armsV = s._arms.value;
    final cover = s._cover.value;
    final wave = s._wave.value;
    final cv = cover.clamp(0.0, 1.2);
    final trail = (-s._hopV * .02).clamp(-8.0, 8.0);
    final flap = s._reduce ? 0.0 : math.sin(tm * 2.1) * 1.6;
    for (final isLeft in [true, false]) {
      final sh = Offset(isLeft ? 62 : 178, 138);
      final rest = Offset(isLeft ? 16 : 224, 206 + flap);
      final up = Offset(isLeft ? 14 : 226, 84);
      final coverP = Offset(isLeft ? 97 : 143, 114);
      var tip = Offset.lerp(rest, up, armsV)!;
      if (!isLeft && wave > .01) {
        final w = Offset(226 + math.sin(tm * 9) * 8, 98 + math.cos(tm * 9) * 4);
        tip = Offset.lerp(tip, w, wave.clamp(0.0, 1.0))!;
      }
      tip = Offset.lerp(tip, coverP, cv)!;
      tip = tip.translate(0, trail * (1 - cv.clamp(0.0, 1.0)));
      _wing(canvas, sh, tip, isLeft, cv);
    }
  }

  void _wing(Canvas canvas, Offset sh, Offset tip, bool left, double cover) {
    final d = tip - sh;
    final len = math.max(d.distance, 1.0);
    final u = d / len;
    final n = left ? Offset(-u.dy, u.dx) : Offset(u.dy, -u.dx);
    final w = 21 * (len / 78).clamp(.8, 1.15) + cover * 9;
    final r1 = sh - n * 9;
    final r2 = sh + n * 5;
    final path = Path()
      ..moveTo(r1.dx, r1.dy)
      ..lineTo(r2.dx, r2.dy)
      ..cubicTo(
        r2.dx + n.dx * w * 1.15 + u.dx * len * .25,
        r2.dy + n.dy * w * 1.15 + u.dy * len * .25,
        tip.dx + n.dx * w * .8 - u.dx * len * .3,
        tip.dy + n.dy * w * .8 - u.dy * len * .3,
        tip.dx,
        tip.dy,
      )
      ..cubicTo(
        tip.dx - n.dx * w * .15 - u.dx * len * .4,
        tip.dy - n.dy * w * .15 - u.dy * len * .4,
        r1.dx + u.dx * len * .55 + n.dx * w * .1,
        r1.dy + u.dy * len * .55 + n.dy * w * .1,
        r1.dx,
        r1.dy,
      )
      ..close();
    // Soft drop shadow so the wing sits on the body.
    canvas.drawPath(
      path.shift(const Offset(0, 2.5)),
      Paint()..color = Colors.black.withValues(alpha: .22),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          sh,
          tip,
          const [Color(0xFF263B7C), Color(0xFF162651), Color(0xFF0F1B3D)],
          const [0, .55, 1],
        ),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeJoin = StrokeJoin.round
        ..color = _rim.withValues(alpha: .95),
    );
    // Feather lines.
    final f = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = _rim.withValues(alpha: .7);
    for (final t in [.36, .58]) {
      final a = sh + u * len * t + n * w * .15;
      final b = sh + u * len * (t + .22) + n * w * .75;
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(
            (a.dx + b.dx) / 2 + n.dx * 3,
            (a.dy + b.dy) / 2 + n.dy * 3,
            b.dx,
            b.dy,
          ),
        f,
      );
    }
  }

  /// Floating orange "?" like the video's confused owl.
  void _question(Canvas canvas, double tm, double amount) {
    final style = PtgText.display(58, color: _owlOrange, weight: 700);
    _q ??= TextPainter(
      text: TextSpan(text: '?', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    _qShadow ??= TextPainter(
      text: TextSpan(
        text: '?',
        style: style.copyWith(color: const Color(0xFFB7AE95)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final bob = s._reduce ? 0.0 : math.sin(tm * 2.4) * 3;
    canvas.save();
    canvas.translate(196, 34 + bob);
    canvas.rotate(.2);
    canvas.scale(.55 + .45 * amount);
    canvas.translate(-_q!.width / 2, -_q!.height / 2);
    _qShadow!.paint(canvas, const Offset(2.5, 3));
    _q!.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _sparkles(Canvas canvas, double tm, double amount) {
    final pts = [
      const Offset(14, 70),
      const Offset(226, 62),
      const Offset(6, 150),
      const Offset(234, 140),
      const Offset(40, 22),
      const Offset(204, 18),
    ];
    for (var i = 0; i < pts.length; i++) {
      final ph = (tm * 1.6 + i * .37) % 1.0;
      final sc = math.sin(ph * math.pi) * amount;
      if (sc <= .02) continue;
      _star(
        canvas,
        pts[i],
        9 + (i % 3) * 3,
        sc,
        i.isEven ? Ptg.gold : _owlOrangeLight,
      );
    }
  }

  void _star(Canvas canvas, Offset c, double r, double scale, Color color) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    canvas.rotate(scale * .6);
    final p = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rr = i.isEven ? r : r * .3;
      final pt = Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawCircle(
      Offset.zero,
      r * .9,
      Paint()..color = color.withValues(alpha: .22),
    );
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PipPainter old) => false;
}
