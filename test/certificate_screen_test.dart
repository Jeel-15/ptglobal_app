// The certificate cards and the in-app view / verify screen, with a record
// captured from the local server.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/certificates/certificate_screen.dart';
import 'package:ptglobal_app/features/certificates/certificates_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _title = 'Excellence — Logic & Aptitude Challenge 2026';

class _Server implements HttpClientAdapter {
  final record = File('test/fixtures/certificate.json').readAsStringSync();
  final paths = <String>[];
  bool broken = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    paths.add(o.path);
    var body = '{"success":true,"message":"ok","data":{}}';
    var status = 200;
    if (o.path == '/dashboard') {
      body =
          '{"success":true,"message":"ok","data":{"certificates":['
          '{"uuid":"u1","title":"$_title","contest":"Logic & Aptitude '
          'Challenge 2026","level":"Level 1",'
          '"issued_at":"2026-11-30T11:01:50+05:30","available":true},'
          '{"uuid":"u2","title":"Merit — Science Olympiad","level":"Level 2",'
          '"available":false}]}}';
    } else if (o.path.startsWith('/certificates/')) {
      if (broken) {
        status = 404;
        body = '{"success":false,"message":"Not found"}';
      } else {
        body = record;
      }
    }
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Server server;
  String? copied;

  setUpAll(() async {
    for (final family in ['Fredoka', 'Nunito']) {
      final loader = FontLoader(family);
      for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
        if (f.path.contains(family)) {
          loader.addFont(
            Future.value(ByteData.sublistView(f.readAsBytesSync())),
          );
        }
      }
      await loader.load();
    }
  });

  Future<void> run(WidgetTester tester, [int n = 15]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(320, 640),
    double scale = 1.6,
  }) async {
    server = server;
    copied = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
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
    await run(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await run(tester, 60);
  }

  setUp(() => server = _Server());

  testWidgets('cards: award shown once; pending has no buttons', (
    tester,
  ) async {
    await show(
      tester,
      Scaffold(body: CertificatesTab(onBrowse: () {})),
      size: const Size(360, 1400),
      scale: 1,
    );
    expect(find.text('EXCELLENCE'), findsOneWidget);
    expect(find.text('Logic & Aptitude Challenge 2026'), findsOneWidget);
    expect(find.text(_title), findsNothing);
    expect(find.text('VIEW CERTIFICATE'), findsOneWidget);
    expect(find.text('Available after results are published.'), findsOneWidget);

    await tester.tap(find.text('VIEW CERTIFICATE'));
    await run(tester);
    expect(server.paths.last, '/certificates/u1');
    expect(find.text('E2E Student One'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('cards fit the smallest phone with the largest text', (
    tester,
  ) async {
    await show(tester, Scaffold(body: CertificatesTab(onBrowse: () {})));
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await run(tester, 3);
    }
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('view screen: details, marks, ranks, copy code', (tester) async {
    await show(tester, const CertificateScreen(uuid: 'u1'));
    expect(find.textContaining('Verified'), findsOneWidget);

    Future<void> reach(Finder f) async {
      await tester.scrollUntilVisible(
        f,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await run(tester, 3);
    }

    await reach(find.text('12 / 17'));
    expect(find.text('70.59%'), findsOneWidget);
    await reach(find.text('National rank'));
    await reach(find.text('6C73HYW'));
    await reach(find.text('COPY CODE'));
    await tester.tap(find.text('COPY CODE'));
    await run(tester);
    expect(copied, '6C73HYW');
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a certificate that cannot load offers a retry', (tester) async {
    server.broken = true;
    await show(tester, const CertificateScreen(uuid: 'u1'), scale: 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('TRY AGAIN'), findsOneWidget);
    server.broken = false;
    await tester.tap(find.text('TRY AGAIN'));
    await run(tester);
    expect(find.text('E2E Student One'), findsOneWidget);
    await close(tester);
  });
}
