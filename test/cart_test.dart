// Cart: items, billing, payment choice, checkout, as in the website's drawer.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/core/theme.dart';
import 'package:ptglobal_app/features/cart/cart_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server implements HttpClientAdapter {
  _Server({this.empty = false, this.reason});
  final bool empty;
  final String? reason;
  Map<String, dynamic>? sent;

  Map<String, dynamic> get _cart => {
    'count': empty ? 0 : 1,
    'lines': [
      if (!empty)
        {
          'id': 5,
          'status': 'ok',
          'price_label': '₹150.00',
          'categories': <Object>[],
          'contest': {'uuid': 'c1', 'name': 'Science Quiz', 'type': 'Quiz'},
        },
    ],
    'totals': {
      'subtotal_label': '₹150.00',
      'gst_label': '₹27.00',
      'total_label': '₹177.00',
    },
    'checkout': {'ready': reason == null, 'reason': reason, 'payable': true},
    'billing': {
      'name': 'Asha',
      'email': 'a@example.test',
      'phone': '9876543210',
      'address': '1 Main Road',
      'city': 'Ahmedabad',
      'state': 'Gujarat',
      'pincode': '380001',
    },
    'payment': {
      'gateways': [
        {'code': 'razorpay', 'label': 'Razorpay'},
      ],
      'default': 'razorpay',
      'sandbox': true,
    },
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    Object data = _cart;
    if (o.path == '/cart/checkout') {
      sent = Map<String, dynamic>.from(o.data as Map);
      data = {
        'cart': {..._cart, 'count': 0},
        'order': {
          'paid': true,
          'lines': [
            {'name': 'Science Quiz', 'contest_uuid': 'c1', 'pending': false},
          ],
        },
      };
    } else if (o.path == '/dashboard') {
      data = <String, Object>{};
    }
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'message': 'You are in! Your contests are ready.',
        'data': data,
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

Future<void> _show(WidgetTester tester, _Server server) async {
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
      child: MaterialApp(
        theme: buildPtgTheme(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const CartScreen(),
      ),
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
  testWidgets('cart, billing, payment, done', (tester) async {
    final server = _Server();
    await _show(tester, server);
    expect(find.text('Science Quiz'), findsOneWidget);
    expect(find.text('₹177.00'), findsOneWidget);
    await tester.tap(find.text('CONTINUE'));
    await _run(tester);
    expect(find.text('Full name'), findsOneWidget);
    await tester.tap(find.text('CONTINUE'));
    await _run(tester);
    expect(find.text('Order summary'), findsOneWidget);
    await tester.tap(find.text('PAY ₹177.00'));
    await _run(tester);
    expect(server.sent!['gateway'], 'razorpay');
    expect((server.sent!['billing'] as Map)['pincode'], '380001');
    expect(find.text("You're in!"), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _done(tester);
  });

  testWidgets('a blocked cart cannot continue', (tester) async {
    await _show(tester, _Server(reason: 'Choose a category for each contest.'));
    expect(find.text('Choose a category for each contest.'), findsOneWidget);
    await tester.tap(find.text('CONTINUE'));
    await _run(tester);
    expect(find.text('Full name'), findsNothing);
    await _done(tester);
  });

  testWidgets('empty cart says so', (tester) async {
    await _show(tester, _Server(empty: true));
    expect(find.text('Your cart is empty'), findsOneWidget);
    await _done(tester);
  });
}
