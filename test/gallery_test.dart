// Art Exhibition: list with filters, like, share and "Apply to buy".
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/gallery/artwork_screen.dart';
import 'package:ptglobal_app/features/gallery/gallery_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  final calls = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final path = o.uri.path.replaceFirst('/api/v1', '');
    calls.add('${o.method} $path ${o.uri.query}');
    final Object data = switch (path) {
      '/gallery' => {
        'entries': [
          {
            'uuid': 'g1',
            'title': 'Colours of India',
            'type_label': 'Painting',
            'student': 'Asha',
            'is_winner': true,
            'winner_rank': 1,
            'like_count': 3,
            'views_count': 9,
          },
        ],
        'types': [
          {'code': 'painting', 'name': 'Painting'},
        ],
      },
      '/gallery/g1' => {
        'title': 'Colours of India',
        'type_label': 'Painting',
        'artist': 'Asha',
        'reference': 'AB12',
        'views_count': 10,
        'like_count': 3,
        'shares_count': 0,
        'liked': false,
        'can_like': true,
        'share_url': 'https://x.test/gallery/g1',
        'auction': {'note': 'Proceeds go to the school.'},
      },
      '/gallery/g1/like' => {'liked': true, 'like_count': 4},
      '/gallery/g1/share' => {'shares_count': 1},
      _ => <String, Object>{},
    };
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'Thanks!',
        'data': data,
        'meta': {'last_page': 1},
      }),
      200,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final _shared = <String>[];

Future<_Server> _show(WidgetTester tester, Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final server = _Server();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 2200);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        shareLinkProvider.overrideWithValue((url) async => _shared.add(url)),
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
          data: MediaQuery.of(c).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await _run(tester);
  return server;
}

Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('list, winner badge and the winners filter', (tester) async {
    final server = await _show(tester, const GalleryScreen());
    expect(find.text('Colours of India'), findsOneWidget);
    expect(find.text('Winner · #1'), findsOneWidget);
    await tester.tap(find.text('Winners'));
    await _run(tester);
    expect(server.calls.last, contains('winners=1'));
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('like, share and send a buying inquiry', (tester) async {
    _shared.clear();
    final server = await _show(tester, const ArtworkScreen(uuid: 'g1'));
    await tester.tap(find.text('LIKE'));
    await _run(tester);
    expect(find.text('10 views · 4 likes · 0 shares'), findsOneWidget);
    await tester.tap(find.text('SHARE'));
    await _run(tester);
    expect(_shared, ['https://x.test/gallery/g1']);
    expect(find.text('10 views · 4 likes · 1 shares'), findsOneWidget);

    await tester.tap(find.text('SEND INQUIRY'));
    await _run(tester);
    expect(find.text('Enter your name and email.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Asha');
    await tester.enterText(find.byType(TextField).at(1), 'a@example.test');
    await tester.tap(find.text('SEND INQUIRY'));
    await _run(tester);
    expect(
      server.calls.any((c) => c.startsWith('POST /gallery/g1/inquire')),
      isTrue,
    );
    expect(find.text('Thanks!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });
}
