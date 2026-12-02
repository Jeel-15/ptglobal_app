// ignore_for_file: avoid_dynamic_calls
// Every main screen, drawn from responses captured from a LOCAL server (all its
// contests, as a college and as a school student), on small and large phones.
// Reports build errors and overflows. Not part of `flutter test`:
//
//   flutter test tool/live_sweep_test.dart --dart-define=CAPTURE=<folder>
//
// <folder> holds college.json / school.json: {"<path>": {status, body}}.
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
import 'package:ptglobal_app/features/profile/edit_profile_screen.dart';
import 'package:ptglobal_app/features/profile/profile_repository.dart';
import 'package:ptglobal_app/features/results/results_screens.dart';
import 'package:ptglobal_app/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dir = String.fromEnvironment('CAPTURE');

/// Image addresses removed: there is no network in widget tests.
Object? _noImages(Object? v) {
  if (v is Map) {
    return {
      for (final e in v.entries)
        '${e.key}':
            RegExp(
              r'image|banner|logo|poster|avatar|promo',
            ).hasMatch('${e.key}')
            ? null
            : _noImages(e.value),
    };
  }
  if (v is List) return v.map(_noImages).toList();
  return v;
}

class _Replay implements HttpClientAdapter {
  _Replay(this.all);
  final Map<String, dynamic> all;
  final missing = <String>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final page = o.queryParameters['page'];
    var key = o.path;
    if (page != null && '$page' != '1') key = '$key?page=$page';
    final hit = all[key] as Map<String, dynamic>?;
    if (hit == null) missing.add(key);
    return ResponseBody.fromString(
      jsonEncode(
        _noImages(hit?['body']) ??
            {'success': true, 'message': 'ok', 'data': {}},
      ),
      (hit?['status'] as int?) ?? 200,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _fonts() async {
  for (final family in ['Fredoka', 'Nunito']) {
    final loader = FontLoader(family);
    for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
      if (f.path.contains(family)) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }
}

const _phones = [
  ('320x640 large text', Size(320, 640), 1.4),
  ('412x915', Size(412, 915), 1.0),
];

void main() {
  setUpAll(_fonts);

  for (final who in ['college', 'school']) {
    for (final (label, size, scale) in _phones) {
      testWidgets('$who on $label', (tester) async {
        final all =
            jsonDecode(File('$_dir/$who.json').readAsStringSync())
                as Map<String, dynamic>;
        final server = _Replay(all);
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);

        final problems = <String>{};
        var where = '';
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          final files = RegExp(r'ptglobal_app/(lib/[\w/]+\.dart:\d+)')
              .allMatches('$d\n${d.stack}')
              .map((m) => m.group(1)!)
              .toSet()
              .take(2)
              .join(' < ');
          problems.add(
            '$where: ${d.exceptionAsString().split('\n').first} [$files]',
          );
        };

        Future<void> wait([int n = 8]) async {
          for (var i = 0; i < n; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        Future<void> scroll() async {
          for (var i = 0; i < 7; i++) {
            final list = find.byType(Scrollable);
            if (list.evaluate().isEmpty) return;
            await tester.drag(
              list.first,
              const Offset(0, -420),
              warnIfMissed: false,
            );
            await wait(2);
          }
        }

        Future<void> show(Widget home) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                prefsProvider.overrideWithValue(prefs),
                apiProvider.overrideWithValue(
                  ApiClient(
                    readToken: () => 't',
                    dio: Dio(
                      BaseOptions(
                        baseUrl: 'http://x',
                        validateStatus: (_) => true,
                      ),
                    )..httpClientAdapter = server,
                  ),
                ),
              ],
              child: MaterialApp(
                theme: buildPtgTheme(),
                builder: (c, child) => MediaQuery(
                  data: MediaQuery.of(c).copyWith(
                    textScaler: TextScaler.linear(scale),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: home,
              ),
            ),
          );
          await wait();
        }

        try {
          where = 'tabs';
          await show(const AppShell());
          await scroll();
          for (final icon in [
            Icons.explore_rounded,
            Icons.flag_rounded,
            Icons.workspace_premium_rounded,
            Icons.person_rounded,
          ]) {
            where = 'tab $icon';
            await tester.tap(find.byIcon(icon).last, warnIfMissed: false);
            await wait();
            await scroll();
          }

          final profile = ProfileData.fromData(
            (all['/profile']['body']['data'] as Map).cast<String, dynamic>(),
          );
          where = 'edit profile';
          await show(EditProfileScreen(data: profile));
          await scroll();

          final contests = [
            for (final p in ['/contests', '/contests?page=2'])
              ...((all[p]?['body']?['data']?['contests'] as List?) ?? const []),
          ];
          for (final c in contests) {
            final uuid = c['uuid'] as String;
            final name = c['name'] as String;
            where = name;
            final summary = ContestDetail.fromData(
              (_noImages(all['/contests/$uuid']['body']['data']) as Map)
                  .cast<String, dynamic>(),
            ).summary;
            await show(ContestDetailScreen(summary: summary));
            await scroll();
            for (final tab in ['Levels', 'Results', 'Awards', 'FAQ']) {
              for (var i = 0; i < 7; i++) {
                await tester.drag(
                  find.byType(Scrollable).first,
                  const Offset(0, 600),
                  warnIfMissed: false,
                );
                await wait(1);
              }
              final chip = find.text(tab);
              if (chip.evaluate().isEmpty) continue;
              where = '$name > $tab';
              await tester.ensureVisible(chip.first);
              await tester.tap(chip.first, warnIfMissed: false);
              await wait();
              await scroll();
            }
            where = '$name > leaderboard';
            await show(LeaderboardScreen(contestUuid: uuid));
            await scroll();
            where = '$name > winners';
            await show(WinnersScreen(contestUuid: uuid));
            await scroll();
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 2));
        } finally {
          FlutterError.onError = old;
        }
        debugPrint('requests not captured: ${server.missing.take(8).toList()}');
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }
}
