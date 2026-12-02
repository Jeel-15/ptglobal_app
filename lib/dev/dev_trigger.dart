import 'package:flutter/material.dart';

import '../core/config/env.dart';
import 'dev_settings_screen.dart';

/// Wrap any widget: tapping it [taps] times in a row opens the hidden
/// developer screen. Uses a raw [Listener] so it never steals the child's own
/// gestures, and ignores drags/scrolls. Returns the child untouched when
/// `Env.devTools` is false (production).
class DevTapTrigger extends StatefulWidget {
  const DevTapTrigger({super.key, required this.child, this.taps = 7});
  final Widget child;
  final int taps;

  @override
  State<DevTapTrigger> createState() => _DevTapTriggerState();
}

class _DevTapTriggerState extends State<DevTapTrigger> {
  int _count = 0;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Offset? _down;

  void _up(PointerUpEvent e) {
    final d = _down;
    _down = null;
    if (d == null || (e.position - d).distance > 12) return; // a drag
    final now = DateTime.now();
    _count = now.difference(_last) > const Duration(milliseconds: 1500)
        ? 1
        : _count + 1;
    _last = now;
    if (_count >= widget.taps) {
      _count = 0;
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const DevSettingsScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Env.devTools) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _down = e.position,
      onPointerUp: _up,
      child: widget.child,
    );
  }
}
