import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/pip.dart';

void main() {
  testWidgets('preview', (tester) async {
    tester.view.physicalSize = const Size(480, 520);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFF019FA2),
              child: Pip(controller: PipController(), size: 480),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      final img =
          await (key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage();
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(
        'tool/icon/out/preview.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
