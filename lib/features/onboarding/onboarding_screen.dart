import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/pip.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../auth/sign_in_screen.dart';

part 'onboarding_scenes.dart';

class _Step {
  const _Step(this.title, this.body, this.bubble, this.cta);
  final String title;
  final String body;
  final String bubble;
  final String cta;
}

const _steps = [
  _Step(
    'Contests that make you shine',
    'Olympiads, quizzes and creative contests built for school and college students, all in one place.',
    "Hi, I'm Pip!",
    'Get started',
  ),
  _Step(
    'Play it like a game',
    'Timed quizzes with big, easy answers and instant autosave. No stress, just focus.',
    'Easy one!',
    'Continue',
  ),
  _Step(
    'Climb the leaderboard',
    'Watch your rank rise and beat your best score. Fair play and verified results.',
    'Top spot!',
    'Continue',
  ),
  _Step(
    'Earn certificates that count',
    'Get verified certificates with your name and school, ready to download and share.',
    'You did it!',
    'Continue',
  ),
  _Step(
    "Who's playing today?",
    'Pick your track so Pip can match the right contests for you.',
    'Tell me!',
    "Let's go!",
  ),
];

const _bg = [
  Ptg.tintTeal,
  Ptg.tintOrange,
  Ptg.tintNavy,
  Ptg.tintTeal,
  Ptg.tintOrange,
];

/// Mascot pose per page: x (fraction of stage width), y (fraction of stage
/// height), scale. Interpolated while swiping so Pip glides between scenes.
const _pipPose = [
  (.50, .60, 1.00),
  (.76, .68, .74),
  (.50, .50, .74),
  (.77, .66, .76),
  (.50, .80, .56),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final _pc = PageController();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  final _pip = PipController();
  int _index = 0;
  int? _track; // 0 school, 1 college
  bool _quizAnswered = false;
  bool _reduce = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    _loop.addListener(_onLoop);
    _applyMood();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pip.hop());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce != _reduce || !_loop.isAnimating) {
      _reduce = reduce;
      if (reduce) {
        _loop.stop();
        _loop.value = .7;
      } else {
        _loop.repeat();
      }
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _pc.dispose();
    _pip.dispose();
    super.dispose();
  }

  void _onLoop() {
    if (_index != 1) return;
    final answered = _loop.value >= .45 && _loop.value < .97;
    if (answered != _quizAnswered) {
      _quizAnswered = answered;
      _applyMood();
      if (answered) {
        _pip.hop();
        Haptics.tap();
      }
    }
  }

  void _applyMood() {
    switch (_index) {
      case 0:
        _pip.mood = PipMood.hello;
        _pip.lookAt(null);
      case 1:
        _pip.mood = _quizAnswered ? PipMood.happy : PipMood.thinking;
        _pip.lookAt(const Offset(-.9, -.1));
      case 2:
        _pip.mood = PipMood.happy;
        _pip.lookAt(null);
      case 3:
        _pip.mood = PipMood.cheer;
        _pip.lookAt(const Offset(-.7, .1));
      case 4:
        _pip.mood = _track == null ? PipMood.idle : PipMood.happy;
        _pip.lookAt(
          _track == null
              ? const Offset(0, -.7)
              : Offset(_track == 0 ? -.8 : .8, -.6),
        );
    }
  }

  void _onPage(int i) {
    setState(() {
      _index = i;
      _quizAnswered = false;
    });
    _applyMood();
    _pip.hop();
    Haptics.tap();
  }

  void _next() {
    if (_index < _steps.length - 1) {
      _pc.nextPage(
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    } else {
      _toSignIn();
    }
  }

  void _back() => _pc.previousPage(
    duration: const Duration(milliseconds: 420),
    curve: Curves.easeOutCubic,
  );

  void _toSignIn() {
    final size = MediaQuery.sizeOf(context);
    Navigator.of(context).push(
      CircleRevealRoute(
        origin: Offset(size.width / 2, size.height - 70),
        builder: (_) => SignInScreen(track: _track),
      ),
    );
  }

  double get _page {
    if (_pc.hasClients && _pc.position.haveDimensions) {
      return _pc.page ?? _index.toDouble();
    }
    return _index.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _steps.length - 1;
    final canContinue = !last || _track != null;
    return AnimatedBuilder(
      animation: _pc,
      builder: (context, _) {
        final p = _page;
        final lo = p.floor().clamp(0, _bg.length - 1);
        final hi = (lo + 1).clamp(0, _bg.length - 1);
        final bg = Color.lerp(_bg[lo], _bg[hi], p - lo)!;
        return Scaffold(
          backgroundColor: bg,
          body: SafeArea(
            child: Column(
              children: [
                _topBar(p),
                Expanded(child: _content(p)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
                  child: Column(
                    children: [
                      ChunkyButton(
                        label: _steps[_index].cta,
                        onPressed: canContinue ? _next : null,
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _toSignIn,
                        child: Text(
                          'I ALREADY HAVE AN ACCOUNT',
                          style: PtgText.display(
                            13.5,
                            color: Ptg.tealDark,
                            weight: 700,
                            spacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _topBar(double p) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: AnimatedOpacity(
                opacity: _index > 0 ? 1 : 0,
                duration: Ptg.base,
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: _index > 0 ? _back : null,
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: Ptg.muted,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                label: 'Step ${_index + 1} of ${_steps.length}',
                child: SegmentedProgress(count: _steps.length, value: p + 1),
              ),
            ),
            SizedBox(
              width: 56,
              child: TextButton(
                onPressed: _toSignIn,
                child: Text(
                  'SKIP',
                  style: PtgText.display(
                    13,
                    color: Ptg.muted,
                    weight: 700,
                    spacing: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(double p) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final stageH = math.min(h * .60, 440.0);
        final pipBase = math.min(math.min(w * .56, stageH * .62), 230.0);
        return Stack(
          children: [
            // Stage: scene props + Pip + speech bubble.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: stageH,
              child: AnimatedBuilder(
                animation: _loop,
                builder: (context, _) => _stage(p, w, stageH, pipBase),
              ),
            ),
            // Pages: swipe surface + text (+ chooser on the last page).
            Positioned.fill(
              child: PageView.builder(
                controller: _pc,
                itemCount: _steps.length,
                onPageChanged: _onPage,
                physics: const BouncingScrollPhysics(),
                itemBuilder: (context, i) => _pageBody(i, p, stageH),
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------- stage --

  Widget _stage(double p, double w, double h, double pipBase) {
    final t = _loop.value;
    final lo = p.floor().clamp(0, _pipPose.length - 1);
    final hi = (lo + 1).clamp(0, _pipPose.length - 1);
    final f = p - lo;
    final a = _pipPose[lo], b = _pipPose[hi];
    final px = a.$1 + (b.$1 - a.$1) * f;
    final py = a.$2 + (b.$2 - a.$2) * f;
    final ps = a.$3 + (b.$3 - a.$3) * f;
    final pipH = pipBase * 260 / 240;
    final cx = px * w, cy = py * h;

    Widget frame(int i, Widget child) {
      final d = i - p;
      final act = (1 - d.abs()).clamp(0.0, 1.0);
      if (act <= .01) return const SizedBox.shrink();
      return Positioned.fill(
        child: Opacity(
          opacity: Curves.easeOut.transform(act),
          child: Transform.translate(
            offset: Offset(d * 80, 0),
            child: Transform.scale(scale: .88 + .12 * act, child: child),
          ),
        ),
      );
    }

    final bubbleW = 150.0;
    final bubbleLeft = (cx - bubbleW / 2).clamp(10.0, w - bubbleW - 10);
    final bubbleTop = cy - pipH * ps / 2 - 40;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        frame(0, _OrbitScene(t: t, w: w, h: h)),
        frame(1, _QuizScene(t: t, w: w, h: h)),
        frame(
          2,
          _PodiumScene(
            t: t,
            w: w,
            h: h,
            act: (1 - (2 - p).abs()).clamp(0.0, 1.0),
          ),
        ),
        frame(3, _CertScene(t: t, w: w, h: h)),
        Positioned(
          left: cx - pipBase / 2,
          top: cy - pipH / 2,
          width: pipBase,
          height: pipH,
          child: Transform.scale(
            scale: ps,
            child: Pip(controller: _pip, size: pipBase, animate: !_reduce),
          ),
        ),
        Positioned(
          left: bubbleLeft,
          top: bubbleTop,
          width: bubbleW,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (c, a) => ScaleTransition(
                scale: a,
                alignment: Alignment.bottomCenter,
                child: FadeTransition(opacity: a, child: c),
              ),
              child: _Bubble(
                key: ValueKey(_index),
                text: _steps[_index].bubble,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------- page body --

  Widget _pageBody(int i, double p, double stageH) {
    final d = (i - p);
    final fade = (1 - d.abs() * 1.5).clamp(0.0, 1.0);
    final s = _steps[i];
    return Column(
      children: [
        SizedBox(
          height: stageH,
          child: i == 4
              ? Opacity(
                  opacity: fade,
                  child: _TrackChooser(
                    selected: _track,
                    onSelect: (v) {
                      setState(() => _track = v);
                      _applyMood();
                      _pip.hop();
                    },
                  ),
                )
              : null,
        ),
        Expanded(
          child: Opacity(
            opacity: fade,
            child: Transform.translate(
              offset: Offset(d * 40, 0),
              // Scrolls only when a small phone with large text needs it.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      s.title,
                      textAlign: TextAlign.center,
                      style: PtgText.display(29, weight: 700, height: 1.1),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.body,
                      textAlign: TextAlign.center,
                      style: PtgText.body(16, color: Ptg.muted, weight: 600),
                    ),
                  ],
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
// Speech bubble
// ======================================================================
