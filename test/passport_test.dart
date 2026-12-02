// The passport screen shows what the website's tab shows.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/profile/passport_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async => ResponseBody.fromString(
    jsonEncode({
      'success': true,
      'message': 'Passport',
      'data': {
        'xp': 40,
        'level': 'Explorer',
        'progress_label': '40 / 100 XP',
        'streak': 2,
        'longest': 5,
        'badges': <Object>[],
        'competencies': [
          {
            'name': 'Knowledge',
            'percent_label': '75%',
            'band': 'Strong',
            'correct': 3,
            'attempted': 4,
          },
        ],
        'ranks': [
          {'scope': 'National', 'rank': 7, 'of': 120},
        ],
      },
    }),
    200,
    headers: {
      'content-type': ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('level, competencies, empty badges and ranks', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 1400);
    addTearDown(tester.view.reset);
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
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const PassportScreen(),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (final t in [
      'Explorer',
      '40 / 100 XP',
      'Streak 2 day(s). Longest 5.',
      'Strong (3/4)',
      'rank 7 of 120',
    ]) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.textContaining('No badges yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
