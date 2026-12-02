// Layout sweep: every main screen on small and large phones, with normal and
// large system fonts. Any RenderFlex overflow or build error fails the test.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/contests/data/contest_models.dart';
import 'package:ptglobal_app/features/contests/presentation/contest_detail_screen.dart';
import 'package:ptglobal_app/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fixture JSON with image URLs removed (no network / path_provider in tests).
Map<String, dynamic> _fixture(String f) {
  final raw = File('test/fixtures/$f').readAsStringSync().replaceAll(
    RegExp(r'"(\w*(image|banner|logo|poster|avatar|icon)\w*url)":"[^"]*"'),
    r'"$1":null',
  );
  final j = jsonDecode(raw) as Map<String, dynamic>;
  _strip(j);
  return j;
}

void _strip(Object? v) {
  if (v is Map<String, dynamic>) {
    for (final k in v.keys.toList()) {
      if (RegExp(r'image|banner|logo|poster|avatar|promo_video').hasMatch(k)) {
        v[k] = null;
      } else {
        _strip(v[k]);
      }
    }
  } else if (v is List) {
    v.forEach(_strip);
  }
}

class _Server implements HttpClientAdapter {
  final detail = _fixture('contest_detail.json');
  final dash = _fixture('dashboard.json');

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    Map<String, dynamic> body;
    final contest = (detail['data'] as Map)['contest'] as Map;
    if (o.path.startsWith('/dashboard')) {
      body = dash;
    } else if (o.path == '/contests') {
      body = {
        'success': true,
        'message': 'ok',
        'data': {
          'contests': [
            for (var i = 0; i < 4; i++)
              {...contest, 'name': '${contest['name']} - ${'long name ' * i}'},
          ],
        },
        'meta': {'current_page': 1, 'last_page': 1},
      };
    } else if (o.path.startsWith('/contests/')) {
      body = detail;
    } else if (o.path.startsWith('/profile')) {
      body = {'success': true, 'message': 'ok', 'data': dash['data']};
    } else {
      body = {'success': true, 'message': 'ok', 'data': {}};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _loadFonts() async {
  for (final f in {
    'Fredoka': 'assets/fonts',
    'Nunito': 'assets/fonts',
  }.entries) {
    final dir = Directory(f.value);
    if (!dir.existsSync()) continue;
    final loader = FontLoader(f.key);
    for (final file in dir.listSync().whereType<File>()) {
      if (file.path.contains(f.key)) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

const _phones = <(String, Size, double)>[
  ('small 320x640', Size(320, 640), 1.0),
  ('normal 360x780', Size(360, 780), 1.0),
  ('large 412x915', Size(412, 915), 1.0),
  ('360 with large font', Size(360, 780), 1.3),
  ('small with huge font', Size(320, 640), 1.6),
];

void main() {
  setUpAll(_loadFonts);

  Future<List<String>> pumpAndCollect(
    WidgetTester tester,
    Size size,
    double textScale,
    Widget home,
    Future<void> Function() drive,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    final problems = <String>{};
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      final all = '${d.toString()}\n${d.stack}';
      final files = RegExp(
        r'ptglobal_app/(lib/[\w/]+\.dart:\d+)',
      ).allMatches(all).map((m) => m.group(1)!).toSet().take(3).join(' < ');
      problems.add('${d.exceptionAsString().split('\n').first} [$files]');
    };
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsProvider.overrideWithValue(prefs),
            apiProvider.overrideWithValue(
              ApiClient(
                readToken: () => 't',
                dio: Dio(
                  BaseOptions(
                    baseUrl: 'http://x/api/v1',
                    validateStatus: (_) => true,
                  ),
                )..httpClientAdapter = _Server(),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildPtgTheme(),
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: home,
          ),
        ),
      );
      await drive();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      FlutterError.onError = old;
    }
    return problems.toList();
  }

  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> scrollAll(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      final list = find.byType(Scrollable);
      if (list.evaluate().isEmpty) return;
      await tester.drag(list.first, const Offset(0, -450), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  for (final (label, size, scale) in _phones) {
    testWidgets('tabs: $label', (tester) async {
      final problems = await pumpAndCollect(
        tester,
        size,
        scale,
        const AppShell(),
        () async {
          await wait(tester);
          await scrollAll(tester);
          for (final icon in [
            Icons.explore_rounded,
            Icons.flag_rounded,
            Icons.workspace_premium_rounded,
            Icons.person_rounded,
          ]) {
            // The bottom navigation icon is the last match on screen.
            await tester.tap(find.byIcon(icon).last, warnIfMissed: false);
            await wait(tester);
            await scrollAll(tester);
          }
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    testWidgets('contest detail: $label', (tester) async {
      final summary = ContestDetail.fromData(
        _fixture('contest_detail.json')['data'] as Map<String, dynamic>,
      ).summary;
      final problems = await pumpAndCollect(
        tester,
        size,
        scale,
        ContestDetailScreen(summary: summary),
        () async {
          await wait(tester);
          await scrollAll(tester);
          for (final tab in ['Levels', 'Results', 'Awards', 'FAQ']) {
            for (var i = 0; i < 6; i++) {
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, 600),
                warnIfMissed: false,
              );
              await tester.pump(const Duration(milliseconds: 100));
            }
            final chip = find.text(tab);
            if (chip.evaluate().isEmpty) continue;
            await tester.ensureVisible(chip.first);
            await tester.tap(chip.first, warnIfMissed: false);
            await wait(tester);
            await scrollAll(tester);
          }
        },
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
