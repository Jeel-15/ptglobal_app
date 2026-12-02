// Books: list with categories, free read button, paid purchase never charges
// when the server cannot confirm it.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/books/book_screen.dart';
import 'package:ptglobal_app/features/books/books_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  _Server({this.book = const {}});
  final Map<String, dynamic> book;

  Map<String, dynamic> get _card => {
    'slug': 'b1',
    'title': 'Maths Made Easy',
    'category': 'Maths',
    'author': 'R. Shah',
    'fee_label': 'INR 99.00',
    'is_paid': true,
    ...book,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    final Object data = o.path == '/books'
        ? {
            'books': [_card],
            'categories': [
              {'slug': 'maths', 'name': 'Maths', 'books': 1},
            ],
          }
        : o.path.endsWith('/pay')
        ? {'paid': false}
        : {..._card, 'has_file': true, 'total_label': '₹99.00'};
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

Future<void> _show(WidgetTester tester, _Server server, Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 1400);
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
      child: MaterialApp(theme: buildPtgTheme(), home: home),
    ),
  );
  await _run(tester);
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
  testWidgets('list shows books with category chips', (tester) async {
    await _show(tester, _Server(), const BooksScreen());
    expect(find.text('Maths Made Easy'), findsWidgets); // cover + caption
    expect(find.text('Maths (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('an unconfirmable payment says nothing was charged', (
    tester,
  ) async {
    await _show(tester, _Server(), const BookScreen(slug: 'b1'));
    await tester.tap(find.text('PAY ₹99.00 & READ'));
    await _run(tester);
    expect(find.textContaining('You have not been charged'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a readable book offers Read now', (tester) async {
    await _show(
      tester,
      _Server(book: {'is_paid': false, 'can_read': true, 'fee_label': 'Free'}),
      const BookScreen(slug: 'b1'),
    );
    expect(find.text('READ NOW'), findsOneWidget);
    await _done(tester);
  });
}
