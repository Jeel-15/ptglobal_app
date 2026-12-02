// The profile tab: details open on tap, every action is reachable, and it
// fits a small phone with large text.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/profile/profile_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final data = switch (o.path) {
      '/profile' => {
        'user': {
          'id': 1,
          'name': 'Asha Rameshbhai Patel',
          'email': 'asha.patel@example-college.ac.in',
          'phone': '9876543210',
        },
        'student': {
          'track': 'college',
          'college': {'name': 'A long college name that needs two lines'},
          'degree': {'name': 'BACHELOR OF ARTS (BA)'},
        },
        'completion': {
          'percent': 25,
          'items': {'Gender': true, 'Address': false, 'Pincode': false},
        },
      },
      _ => {
        'dashboard': {
          'best_percent': 71,
          'stats': [
            {'label': 'Contests', 'value': 3},
          ],
        },
        'certificates': <Object>[],
      },
    };
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'message': 'ok', 'data': data}),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('details open, shortcuts work, nothing overflows', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'PTGLOBALEDU',
      packageName: 'x',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    var certificates = 0;

    Future<void> run([int n = 12]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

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
              textScaler: const TextScaler.linear(1.6),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: ProfileTab(onOpenCertificates: () => certificates++),
          ),
        ),
      ),
    );
    await run();

    Future<void> reach(Finder f) async {
      await tester.scrollUntilVisible(
        f,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(f);
      await run(4);
    }

    await reach(find.text('Certificates'));
    await tester.tap(find.text('Certificates'));
    expect(certificates, 1);

    await reach(find.text('+ Pincode'));
    expect(find.text('+ Gender'), findsNothing, reason: 'already filled');

    await reach(find.text('Campus'));
    expect(find.text('BACHELOR OF ARTS (BA)'), findsNothing);
    await tester.tap(find.text('Campus'));
    await run();
    await reach(find.text('BACHELOR OF ARTS (BA)'));

    for (final label in [
      'Account & security',
      'Contact support',
      'Privacy policy',
      'About PTGLOBALEDU',
      'Sign out',
    ]) {
      await reach(find.text(label));
    }
    await tester.tap(find.text('Sign out'));
    await run();
    expect(find.text('Sign out?'), findsOneWidget, reason: 'asks first');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await run(60);
  });
}
