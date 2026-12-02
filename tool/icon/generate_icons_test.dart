// Generates every launcher icon from the real Pip painter (brand = app mascot).
// Run from the project root:  flutter test tool/icon/generate_icons_test.dart
// Outputs: Android mipmaps (legacy + adaptive layers + themed monochrome),
// iOS AppIcon set, Play Store 512 and a mask preview in tool/icon/out/.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/pip.dart';

const _s = 1024.0;

/// Pip drawn so that unit point [focus] (240x260 space) sits at the centre,
/// at [scale] pixels per unit.
class _Owl extends StatelessWidget {
  const _Owl({required this.scale, required this.focus});
  final double scale;
  final Offset focus;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _s,
    height: _s,
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: _s / 2 - focus.dx * scale,
          top: _s / 2 - focus.dy * scale,
          width: 240 * scale,
          height: 260 * scale,
          child: Pip(controller: PipController(), size: 240 * scale),
        ),
      ],
    ),
  );
}

class _Backdrop extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * .5, size.height * .38),
          size.width * .78,
          const [Color(0xFF2FD0C8), Color(0xFF02A3A5), Color(0xFF016A77)],
          const [0, .52, 1],
        ),
    );
    // soft halo behind the head
    c.drawCircle(
      Offset(size.width * .5, size.height * .47),
      size.width * .29,
      Paint()..color = Colors.white.withValues(alpha: .12),
    );
    _spark(c, Offset(size.width * .205, size.height * .43), size.width * .038);
    _spark(c, Offset(size.width * .8, size.height * .6), size.width * .028);
  }

  void _spark(Canvas c, Offset o, double r) {
    final p = Path()..moveTo(o.dx, o.dy - r);
    for (var i = 1; i <= 4; i++) {
      final a = -math.pi / 2 + i * math.pi / 2;
      final m = a - math.pi / 4;
      p.quadraticBezierTo(
        o.dx + math.cos(m) * r * .18,
        o.dy + math.sin(m) * r * .18,
        o.dx + math.cos(a) * r,
        o.dy + math.sin(a) * r,
      );
    }
    c.drawPath(p, Paint()..color = const Color(0xFFFFD36B));
  }

  @override
  bool shouldRepaint(_Backdrop old) => false;
}

/// One-colour silhouette for Android 13 themed icons (the system tints it).
class _Mono extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(_adaptiveScale);
    c.translate(-_adaptiveFocus.dx, -_adaptiveFocus.dy);
    c.saveLayer(null, Paint());
    final fill = Paint()..color = Colors.white;
    final hole = Paint()..blendMode = BlendMode.clear;
    c.drawOval(const Rect.fromLTRB(52, 56, 188, 236), fill); // body
    for (final o in const [Offset(91, 113), Offset(149, 113)]) {
      c.drawCircle(o, 27, hole); // glasses
      c.drawCircle(o, 13, fill); // pupils
    }
    c.drawPath(
      Path()
        ..moveTo(111, 120)
        ..lineTo(129, 120)
        ..lineTo(120, 139)
        ..close(),
      fill,
    );
    c.drawCircle(const Offset(120, 194), 40, hole); // belly
    final cap = Path()
      ..moveTo(48, 49)
      ..lineTo(120, 17)
      ..lineTo(192, 49)
      ..lineTo(120, 80)
      ..close();
    // gap around the cap so it reads apart from the head
    c.drawPath(
      cap,
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11,
    );
    c.drawPath(cap, fill);
    c.drawLine(
      const Offset(186, 50),
      const Offset(192, 92),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(const Offset(192, 93), 8, fill); // tassel
    c.restore();
  }

  @override
  bool shouldRepaint(_Mono old) => false;
}

// Adaptive layers: only the centre 72/108 is visible, keep the face inside it.
const _adaptiveScale = 3.52;
const _adaptiveFocus = Offset(120, 96);
// Legacy / iOS / store: the whole square is visible, so the owl is larger.
const _fullScale = 4.45;
const _fullFocus = Offset(120, 106);

Widget _background() =>
    CustomPaint(size: const Size(_s, _s), painter: _Backdrop());
Widget _foreground() =>
    const _Owl(scale: _adaptiveScale, focus: _adaptiveFocus);
Widget _mono() => CustomPaint(size: const Size(_s, _s), painter: _Mono());
Widget _full() => SizedBox(
  width: _s,
  height: _s,
  child: Stack(
    children: [
      _background(),
      const _Owl(scale: _fullScale, focus: _fullFocus),
    ],
  ),
);

/// Legacy launchers (Android < 8) get no mask: bake rounded corners.
Widget _legacy() => Padding(
  padding: const EdgeInsets.all(_s * .04),
  child: FittedBox(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(_s * .2),
      child: _full(),
    ),
  ),
);

Future<void> _render(
  WidgetTester tester,
  Widget art,
  Map<String, int> files,
) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(width: _s, height: _s, child: art),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(() async {
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    for (final f in files.entries) {
      final img = await box.toImage(pixelRatio: f.value / _s);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(f.key)
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      img.dispose();
    }
  });
}

/// How a launcher shows an adaptive icon: centre crop of the layers + mask.
Widget _masked(double size, double radius, {bool themed = false}) => ClipRRect(
  borderRadius: BorderRadius.circular(radius),
  child: SizedBox(
    width: size,
    height: size,
    child: OverflowBox(
      maxWidth: size * 1.5,
      maxHeight: size * 1.5,
      minWidth: size * 1.5,
      minHeight: size * 1.5,
      child: FittedBox(
        child: SizedBox(
          width: _s,
          height: _s,
          child: themed
              ? ColoredBox(
                  color: const Color(0xFF1F3A3D),
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      Color(0xFFBDEDE6),
                      BlendMode.srcIn,
                    ),
                    child: _mono(),
                  ),
                )
              : Stack(children: [_background(), _foreground()]),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('generate launcher icons', (tester) async {
    tester.view.physicalSize = const Size(_s, _s);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const res = 'android/app/src/main/res';
    const densities = {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0,
    };
    Map<String, int> mip(String name, int dp) => {
      for (final d in densities.entries)
        '$res/mipmap-${d.key}/$name.png': (dp * d.value).round(),
    };

    await _render(tester, _background(), mip('ic_launcher_background', 108));
    await _render(tester, _foreground(), mip('ic_launcher_foreground', 108));
    await _render(tester, _mono(), mip('ic_launcher_monochrome', 108));
    await _render(tester, _legacy(), mip('ic_launcher', 48));

    File('$res/mipmap-anydpi-v26/ic_launcher.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n',
      );

    // iOS file names encode the size, e.g. Icon-App-20x20@3x.png
    final ios = Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset');
    final iosFiles = <String, int>{};
    if (ios.existsSync()) {
      final re = RegExp(r'Icon-App-([\d.]+)x[\d.]+@(\d)x\.png$');
      for (final f in ios.listSync().whereType<File>()) {
        final m = re.firstMatch(f.path);
        if (m != null) {
          iosFiles[f.path] =
              (double.parse(m.group(1)!) * int.parse(m.group(2)!)).round();
        }
      }
    }
    await _render(tester, _full(), {
      ...iosFiles,
      'tool/icon/out/play_store_512.png': 512,
      'tool/icon/out/app_icon_1024.png': 1024,
    });

    // Review sheet: circle, squircle, rounded square, themed, small sizes.
    await _render(
      tester,
      ColoredBox(
        color: const Color(0xFFEDEFF3),
        child: Center(
          child: Wrap(
            spacing: 60,
            runSpacing: 60,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _masked(300, 150),
              _masked(300, 96),
              _masked(300, 56),
              _masked(300, 150, themed: true),
              _masked(96, 48),
              _masked(48, 24),
            ],
          ),
        ),
      ),
      {'tool/icon/out/mask_preview.png': 1024},
    );
  });
}
