import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';

import 'pip.dart';
import 'theme.dart';
import 'widgets.dart';

/// Pull-to-refresh starring Pip, the PTGLOBALEDU owl.
///
/// The content slides down and reveals a small "stage":
///  * pulling  - Pip rises from behind the list and watches your finger;
///               the meter fills so you know how much further to pull
///  * armed    - Pip hops, the meter turns orange, one haptic tick
///  * loading  - Pip cheers while we fetch
///  * done     - "All fresh!" (or a sad Pip if the refresh failed)
///
/// Every state is also spoken through the caption, and Pip itself honours the
/// system "remove animations" setting.
class PipRefresh extends StatefulWidget {
  const PipRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.loadingText = 'Fetching fresh data…',
    this.failed,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// Screen-specific caption while loading.
  final String loadingText;

  /// Read after [onRefresh] completes. The app's notifiers keep errors in
  /// state instead of throwing, so this tells Pip how it went.
  final bool Function()? failed;

  static const extent = 136.0;

  @override
  State<PipRefresh> createState() => _PipRefreshState();
}

class _PipRefreshState extends State<PipRefresh> {
  final _pip = PipController();
  bool _failed = false;

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    _failed = false;
    // Long enough to read as a real check, never slower than the network.
    final minimum = Future<void>.delayed(const Duration(milliseconds: 650));
    try {
      await widget.onRefresh();
      _failed = widget.failed?.call() ?? false;
    } catch (_) {
      _failed = true;
    }
    await minimum;
  }

  void _onState(IndicatorStateChange change) {
    switch (change.newState) {
      case IndicatorState.dragging:
        _pip.mood = PipMood.idle;
        _pip.lookAt(const Offset(0, .9));
      case IndicatorState.armed:
        Haptics.press();
        _pip.mood = PipMood.happy;
        _pip.hop();
      case IndicatorState.settling:
      case IndicatorState.loading:
        _pip.lookAt(null);
        _pip.mood = PipMood.cheer;
      case IndicatorState.complete:
        if (_failed) {
          Haptics.tap();
          _pip.mood = PipMood.sad;
        } else {
          Haptics.success();
          _pip.mood = PipMood.happy;
          _pip.hop();
        }
      case IndicatorState.idle:
        _pip.lookAt(null);
        _pip.mood = PipMood.idle;
      case IndicatorState.canceling:
      case IndicatorState.finalizing:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomRefreshIndicator(
      onRefresh: _run,
      offsetToArmed: 104,
      onStateChanged: _onState,
      durations: const RefreshIndicatorDurations(
        settleDuration: Duration(milliseconds: 220),
        completeDuration: Duration(milliseconds: 850),
        finalizeDuration: Duration(milliseconds: 260),
        cancelDuration: Duration(milliseconds: 220),
      ),
      builder: (context, child, controller) {
        final v = controller.value.clamp(0.0, 1.5);
        final offset = PipRefresh.extent * v;
        return Stack(
          children: [
            if (v > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: offset,
                child: _Stage(
                  controller: controller,
                  pip: _pip,
                  failed: _failed,
                  loadingText: widget.loadingText,
                ),
              ),
            Transform.translate(offset: Offset(0, offset), child: child),
          ],
        );
      },
      child: ScrollConfiguration(
        // The stage replaces Android's stretch/glow at the top edge.
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: widget.child,
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({
    required this.controller,
    required this.pip,
    required this.failed,
    required this.loadingText,
  });

  final IndicatorController controller;
  final PipController pip;
  final bool failed;
  final String loadingText;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final pull = controller.value.clamp(0.0, 1.0);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final armed = state == IndicatorState.armed;
    final loading =
        state == IndicatorState.loading || state == IndicatorState.settling;
    final done =
        state == IndicatorState.complete ||
        (state == IndicatorState.finalizing);

    final caption = done
        ? (failed ? 'Could not update' : 'All fresh!')
        : loading
        ? loadingText
        : armed
        ? 'Let go!'
        : 'Pull to refresh';
    final tone = done && failed
        ? Ptg.dangerDark
        : done
        ? Ptg.tealDark
        : armed
        ? Ptg.orangeDark
        : Ptg.muted;

    // Pip rises from behind the content as you pull.
    final rise = reduce ? 0.0 : (1 - Curves.easeOutCubic.transform(pull)) * 52;
    final scale = reduce ? 1.0 : .72 + .28 * pull;

    return ClipRect(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00E6F7F8), Ptg.tintTeal],
          ),
        ),
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          minHeight: PipRefresh.extent,
          maxHeight: PipRefresh.extent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                height: 82,
                child: Transform.translate(
                  offset: Offset(0, rise),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.bottomCenter,
                    child: Pip(controller: pip, size: 72),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                liveRegion: true,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Row(
                    key: ValueKey(caption),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (done) ...[
                        Icon(
                          failed
                              ? Icons.cloud_off_rounded
                              : Icons.check_circle_rounded,
                          size: 15,
                          color: tone,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        caption,
                        style: PtgText.body(12.5, weight: 850, color: tone),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _Meter(value: pull, armed: armed, busy: loading, done: done),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin pill that fills with the pull, then sweeps while loading.
class _Meter extends StatelessWidget {
  const _Meter({
    required this.value,
    required this.armed,
    required this.busy,
    required this.done,
  });
  final double value;
  final bool armed;
  final bool busy;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = armed ? Ptg.orange : Ptg.teal;
    return SizedBox(
      width: 56,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: busy ? null : (done ? 1 : value),
          backgroundColor: Ptg.line,
          color: color,
        ),
      ),
    );
  }
}
