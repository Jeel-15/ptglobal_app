import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/ui.dart';

/// A picture, or a coloured poster drawn from the title when the server has
/// none. The same title always gets the same colours.
class Poster extends StatelessWidget {
  const Poster({
    super.key,
    required this.title,
    this.url,
    this.width,
    this.height,
    this.radius = 18,
    this.book = false,
    this.fit = BoxFit.cover,
    this.printTitle = false,
  });

  /// A book cover: a spine, and the shapes kept low so the title stays clear.
  final bool book;
  final String title;
  final String? url;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  /// Write the title on a drawn book cover (a real picture has its own).
  final bool printTitle;

  static const _palettes = [
    (Ptg.navy, Ptg.teal, Ptg.orange),
    (Ptg.teal, Ptg.tealLight, Ptg.orange),
    (Ptg.orangeLight, Ptg.orange, Ptg.navy),
    (Ptg.tintTeal, Ptg.teal, Ptg.navy),
    (Ptg.tintOrange, Ptg.orange, Ptg.teal),
  ];

  static (Color, Color, Color) colorsFor(String title) =>
      _palettes[title.codeUnits.fold<int>(0, (a, c) => a + c) %
          _palettes.length];

  @override
  Widget build(BuildContext context) {
    final colors = colorsFor(title);
    final paint = CustomPaint(
      painter: _PosterPainter(colors, book),
      child: SizedBox(width: width, height: height),
    );
    final drawn = book && printTitle
        ? Stack(
            fit: StackFit.passthrough,
            children: [
              paint,
              Positioned(
                left: 14,
                right: 8,
                top: 14,
                child: Text(
                  title,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.display(
                    15,
                    weight: 700,
                    color: colors.$1.computeLuminance() < .4
                        ? Colors.white
                        : Ptg.navy,
                  ),
                ),
              ),
            ],
          )
        : paint;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? drawn
          : NetImage(
              url,
              width: width,
              height: height,
              fit: fit,
              fallback: drawn,
            ),
    );
  }
}

class _PosterPainter extends CustomPainter {
  _PosterPainter(this.colors, this.book);
  final (Color, Color, Color) colors;
  final bool book;

  @override
  void paint(Canvas canvas, Size size) {
    final (ground, big, small) = colors;
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final r = size.shortestSide;
    if (book) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, 7, size.height),
        Paint()..color = small,
      );
      canvas.drawCircle(
        Offset(size.width * .68, size.height * .78),
        r * .26,
        Paint()..color = big,
      );
      canvas.drawCircle(
        Offset(size.width * .86, size.height * .64),
        r * .14,
        Paint()..color = small,
      );
      return;
    }
    canvas.drawCircle(
      Offset(size.width * .78, size.height * .22),
      r * .42,
      Paint()..color = big,
    );
    canvas.drawCircle(
      Offset(size.width * .22, size.height * .86),
      r * .3,
      Paint()..color = small,
    );
  }

  @override
  bool shouldRepaint(_PosterPainter old) =>
      old.colors != colors || old.book != book;
}
