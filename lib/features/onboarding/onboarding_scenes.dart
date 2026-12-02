part of 'onboarding_screen.dart';

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Ptg.line, width: 2),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: PtgText.display(16, weight: 650),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -6),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  right: BorderSide(color: Ptg.line, width: 2),
                  bottom: BorderSide(color: Ptg.line, width: 2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ======================================================================
// Scene 1: orbiting badges (the "world of contests")
// ======================================================================

class _OrbitScene extends StatelessWidget {
  const _OrbitScene({required this.t, required this.w, required this.h});
  final double t, w, h;

  static const _items = [
    (Icons.emoji_events_rounded, Ptg.orange, Ptg.orangeDark),
    (Icons.workspace_premium_rounded, Ptg.teal, Ptg.tealDark),
    (Icons.menu_book_rounded, Ptg.navy, Ptg.navyDeep),
    (Icons.bolt_rounded, Ptg.gold, Color(0xFFD9A100)),
  ];

  @override
  Widget build(BuildContext context) {
    final cx = w / 2, cy = h * .34;
    final rx = w * .38, ry = h * .15;
    final list = <(double, Widget)>[];
    for (var i = 0; i < _items.length; i++) {
      final ang = 2 * math.pi * (t + i / _items.length);
      final depth = (math.sin(ang) + 1) / 2; // 0 far .. 1 near
      final sc = .72 + .36 * depth;
      final x = cx + math.cos(ang) * rx;
      final y = cy + math.sin(ang) * ry;
      final it = _items[i];
      list.add((
        depth,
        Positioned(
          left: x - 30,
          top: y - 30,
          child: Opacity(
            opacity: .55 + .45 * depth,
            child: Transform.scale(
              scale: sc,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: it.$2,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(color: it.$3, offset: const Offset(0, 4)),
                  ],
                ),
                child: Icon(it.$1, color: Colors.white, size: 30),
              ),
            ),
          ),
        ),
      ));
    }
    list.sort((a, b) => a.$1.compareTo(b.$1));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Soft halo under Pip.
        Positioned(
          left: w / 2 - w * .36,
          top: h * .30,
          width: w * .72,
          height: w * .72,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Ptg.teal.withValues(alpha: .20),
                  Ptg.teal.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        ...list.map((e) => e.$2),
      ],
    );
  }
}

// ======================================================================
// Scene 2: a live mini-quiz that answers itself
// ======================================================================

class _QuizScene extends StatelessWidget {
  const _QuizScene({required this.t, required this.w, required this.h});
  final double t, w, h;

  static const _opts = ['Venus', 'Mars', 'Jupiter', 'Saturn'];

  @override
  Widget build(BuildContext context) {
    final cw = w * .56;
    final pick = Curves.easeOutBack.transform(
      ((t - .42) / .12).clamp(0.0, 1.0),
    ); // selected progress
    final show = t < .97;
    final timer = (1 - (t / .45).clamp(0.0, 1.0) * .45);
    return Stack(
      children: [
        Positioned(
          left: w * .05,
          top: h * .06,
          width: cw,
          height: h * .84,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Ptg.line, width: 2),
              boxShadow: const [
                BoxShadow(color: Ptg.line, offset: Offset(0, 5)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Ptg.tintNavy,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Q 3 / 10',
                        style: PtgText.display(12.5, weight: 650),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: timer,
                            strokeWidth: 4,
                            strokeCap: StrokeCap.round,
                            backgroundColor: Ptg.tintNavy,
                            color: Ptg.orange,
                          ),
                          Text(
                            '${(20 * timer).ceil()}',
                            style: PtgText.display(12, weight: 700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Which planet is known as the Red Planet?',
                  style: PtgText.body(13.5, weight: 800, height: 1.25),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < _opts.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _opt(_opts[i], i == 1, pick, show),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _opt(String label, bool correct, double pick, bool show) {
    final on = correct && show ? pick.clamp(0.0, 1.0) : 0.0;
    return Transform.scale(
      scale: correct ? 1 - .03 * math.sin(on.clamp(0, 1) * math.pi) : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Color.lerp(Colors.white, Ptg.tintTeal, on),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Color.lerp(Ptg.line, Ptg.teal, on)!,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: PtgText.body(
                  14,
                  weight: 800,
                  color: Color.lerp(Ptg.navy, Ptg.tealDark, on)!,
                ),
              ),
            ),
            if (on > .05)
              Transform.scale(
                scale: on,
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Ptg.teal,
                  size: 22,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// Scene 3: podium rising, crown bouncing
// ======================================================================

class _PodiumScene extends StatelessWidget {
  const _PodiumScene({
    required this.t,
    required this.w,
    required this.h,
    required this.act,
  });
  final double t, w, h, act;

  @override
  Widget build(BuildContext context) {
    final bw = w * .25;
    const gap = 8.0;
    final base = h * .92;
    // (rank, height fraction, color, shadow, delay)
    final bars = [
      (2, .20, Ptg.teal, Ptg.tealDark, .18),
      (1, .31, Ptg.orange, Ptg.orangeDark, .0),
      (3, .14, Ptg.navySoft, Ptg.navy, .32),
    ];
    final total = bw * 3 + gap * 2;
    final left0 = (w - total) / 2;
    final children = <Widget>[];
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final grow = Curves.easeOutBack.transform(
        ((act * 1.25 - b.$5)).clamp(0.0, 1.0),
      );
      final breathe = 1 + math.sin(t * 2 * math.pi + i) * .012;
      final bh = h * b.$2 * grow * breathe;
      children.add(
        Positioned(
          left: left0 + i * (bw + gap),
          top: base - bh,
          width: bw,
          height: bh,
          child: Container(
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: b.$3,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
              boxShadow: [BoxShadow(color: b.$4, offset: const Offset(0, 5))],
            ),
            child: Text(
              '${b.$1}',
              style: PtgText.display(26, color: Colors.white, weight: 700),
            ),
          ),
        ),
      );
    }
    // Floor line.
    children.add(
      Positioned(
        left: w * .08,
        right: w * .08,
        top: base + 5,
        height: 4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Ptg.navy.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
    // Floating score chip.
    final chipT = (t * 2) % 1.0;
    children.add(
      Positioned(
        left: left0 + bw + gap - 6,
        top: h * .06 - math.sin(chipT * math.pi) * 6,
        child: Opacity(
          opacity: act,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Ptg.navy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.trending_up_rounded,
                  color: Ptg.tealLight,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  '+${(120 + 360 * Curves.easeOut.transform((t * 1.6).clamp(0, 1))).round()} pts',
                  style: PtgText.display(13, color: Colors.white, weight: 650),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Stack(clipBehavior: Clip.none, children: children);
  }
}

// ======================================================================
// Scene 4: certificate with a stamping seal
// ======================================================================

class _CertScene extends StatelessWidget {
  const _CertScene({required this.t, required this.w, required this.h});
  final double t, w, h;

  @override
  Widget build(BuildContext context) {
    final st = ((t - .12) / .2).clamp(0.0, 1.0);
    final fadeOut = (1 - ((t - .9) / .1).clamp(0.0, 1.0));
    final seal = Curves.easeOutBack.transform(st);
    final cw = w * .60, ch = h * .76;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: w * .06,
          top: h * .08,
          width: cw,
          height: ch,
          child: Transform.rotate(
            angle: -.05,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Ptg.navy.withValues(alpha: .16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Ptg.orange, width: 3),
                ),
                child: Column(
                  children: [
                    Text(
                      'CERTIFICATE',
                      style: PtgText.display(
                        15,
                        weight: 700,
                        spacing: 3,
                        color: Ptg.navy,
                      ),
                    ),
                    Text(
                      'of Achievement',
                      style: PtgText.body(11.5, color: Ptg.muted, weight: 700),
                    ),
                    const Spacer(),
                    Text(
                      'Aarav Patel',
                      style: PtgText.display(23, color: Ptg.teal, weight: 700),
                    ),
                    Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 14,
                      ),
                      color: Ptg.line,
                    ),
                    Text(
                      'National Science Olympiad',
                      textAlign: TextAlign.center,
                      style: PtgText.body(11, weight: 800),
                    ),
                    Text(
                      'Level 2  ·  Rank 1',
                      style: PtgText.body(10.5, color: Ptg.muted, weight: 700),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: Ptg.tintNavy,
                          ),
                          child: const Icon(
                            Icons.qr_code_2_rounded,
                            size: 26,
                            color: Ptg.navy,
                          ),
                        ),
                        const Spacer(),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Seal: stamps in.
        Positioned(
          left: w * .06 + cw - 56,
          top: h * .08 + ch - 64,
          child: Opacity(
            opacity: (st * 2).clamp(0.0, 1.0) * fadeOut,
            child: Transform.rotate(
              angle: .2 * (1 - seal),
              child: Transform.scale(
                scale: 2.3 - 1.3 * seal,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Ptg.gold,
                    border: Border.all(
                      color: const Color(0xFFE5A800),
                      width: 4,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0xFFB88500), offset: Offset(0, 4)),
                    ],
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
            ),
          ),
        ),
        // Impact ring.
        if (st > .85 && st < 1 || (t > .3 && t < .5))
          Positioned(
            left: w * .06 + cw - 56 - ((t - .3).clamp(0.0, .2) * 160),
            top: h * .08 + ch - 64 - ((t - .3).clamp(0.0, .2) * 160),
            child: Opacity(
              opacity: (1 - ((t - .3) / .2).clamp(0.0, 1.0)) * .6,
              child: Container(
                width: 62 + ((t - .3).clamp(0.0, .2) * 320),
                height: 62 + ((t - .3).clamp(0.0, .2) * 320),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Ptg.gold, width: 3),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ======================================================================
// Scene 5: pick your track (interactive)
// ======================================================================

class _TrackChooser extends StatelessWidget {
  const _TrackChooser({required this.selected, required this.onSelect});
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: 166,
          child: Row(
            children: [
              Expanded(
                child: _TrackCard(
                  icon: Icons.backpack_rounded,
                  title: 'School',
                  sub: 'Classes 1 to 12',
                  color: Ptg.orange,
                  dark: Ptg.orangeDark,
                  selected: selected == 0,
                  onTap: () => onSelect(0),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _TrackCard(
                  icon: Icons.school_rounded,
                  title: 'College',
                  sub: 'UG and PG',
                  color: Ptg.teal,
                  dark: Ptg.tealDark,
                  selected: selected == 1,
                  onTap: () => onSelect(1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.icon,
    required this.title,
    required this.sub,
    required this.color,
    required this.dark,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String title, sub;
  final Color color, dark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $sub',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Ptg.base,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? Color.lerp(Colors.white, color, .12)
                : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? color : Ptg.line, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: selected ? dark : Ptg.line,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.1 : 1,
                    duration: Ptg.emphasis,
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: dark, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Icon(icon, color: Colors.white, size: 32),
                    ),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: AnimatedScale(
                      scale: selected ? 1 : 0,
                      duration: Ptg.emphasis,
                      curve: Curves.easeOutBack,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: color,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(title, style: PtgText.display(20, weight: 700)),
              Text(
                sub,
                style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
