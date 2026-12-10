import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Text that "decodes" into place: random characters lock in left to right.
/// The real text is always laid out (so size never jumps) and is what a screen
/// reader hears. With Reduce Motion it just shows the text.
class DecodeText extends StatefulWidget {
  const DecodeText(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 2,
    this.duration = const Duration(milliseconds: 480),
    this.textAlign,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final Duration duration;
  final TextAlign? textAlign;

  static const _glyphs = 'ABCDEFGHJKMNPRSTUVWXYZ0123456789#%&*+=';

  /// What is shown at progress `t` (0..1): the first part is real, the rest is
  /// noise. Spaces are kept so words keep their shape.
  static String frame(String text, double t, int seed) {
    if (t >= 1) return text;
    final rnd = math.Random(seed);
    final lock = (text.length * t).floor();
    final b = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (i < lock || c == ' ') {
        b.write(c);
      } else {
        b.write(_glyphs[rnd.nextInt(_glyphs.length)]);
      }
    }
    return b.toString();
  }

  @override
  State<DecodeText> createState() => _DecodeTextState();
}

class _DecodeTextState extends State<DecodeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void didUpdateWidget(DecodeText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final base = Text(
      widget.text,
      style: widget.style,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: widget.textAlign,
    );
    if (reduce) return base;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          if (_c.value >= 1) return base;
          return Stack(
            children: [
              Opacity(opacity: 0, child: base),
              Text(
                DecodeText.frame(
                  widget.text,
                  Curves.easeOut.transform(_c.value),
                  (_c.value * 24).floor(),
                ),
                style: widget.style,
                maxLines: widget.maxLines,
                overflow: TextOverflow.ellipsis,
                textAlign: widget.textAlign,
              ),
            ],
          );
        },
      ),
    );
  }
}
