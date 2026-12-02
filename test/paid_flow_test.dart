// Paid contest flow against a fake server and a fake Razorpay sheet.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/core/network/api_client.dart';
import 'package:ptglobal_app/core/providers.dart';
import 'package:ptglobal_app/features/contests/data/contest_models.dart';
import 'package:ptglobal_app/features/contests/data/payment_guard.dart';
import 'package:ptglobal_app/features/contests/presentation/registration_flow.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Scripted server. `verify` is a queue: 'net' drops the connection.
class FakeServer implements HttpClientAdapter {
  List<Object> verify = [200];
  bool bypassPaid = false;
  String? payError;
  final calls = <String>[];
  Map<String, dynamic>? verifyBody;

  int count(String path) => calls.where((c) => c.contains(path)).length;

  ResponseBody _json(int status, Map<String, dynamic> body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          'content-type': ['application/json'],
        },
      );

  Map<String, dynamic> _ok(String message, Map<String, dynamic> data) => {
    'success': true,
    'message': message,
    'data': data,
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    calls.add('${o.method} ${o.path}');
    if (o.path.endsWith('/register')) {
      return _json(
        200,
        _ok('Registered. Complete payment.', {
          'needs_payment': true,
          'srn': 'SRN123',
        }),
      );
    }
    if (o.path.endsWith('/pay')) {
      if (payError != null) {
        return _json(422, {
          'success': false,
          'message': payError,
          'errors': {
            'gateway': [payError],
          },
        });
      }
      return _json(
        200,
        _ok(bypassPaid ? 'Payment received.' : 'Payment order created.', {
          'payment': {
            'uuid': 'pay-1',
            'paid': bypassPaid,
            'gateway_payload': {
              'key': 'rzp_test_x',
              'order_id': 'order_1',
              'amount': 11800,
              'currency': 'INR',
            },
          },
        }),
      );
    }
    if (o.path.endsWith('/razorpay/verify')) {
      verifyBody = Map<String, dynamic>.from(o.data as Map);
      final next = verify.length > 1 ? verify.removeAt(0) : verify.first;
      if (next == 'net') {
        throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        );
      }
      if (next == 422) {
        return _json(422, {
          'success': false,
          'message': 'Gateway signature verification failed.',
        });
      }
      return _json(200, _ok('Payment successful. You are confirmed.', {}));
    }
    return _json(404, {'success': false, 'message': 'n/a'});
  }

  @override
  void close({bool force = false}) {}
}

const _paid = CheckoutPaid(
  orderId: 'order_1',
  paymentId: 'pay_rzp_1',
  signature: 'sig_1',
);

void main() {
  late FakeServer server;
  late SharedPreferences prefs;
  late CheckoutOutcome outcome;
  late List<Map<String, dynamic>> sheets;
  late WidgetRef ref;
  bool? result;

  final detail = ContestDetail.fromData({
    'contest': {'uuid': 'c1', 'slug': 'paid', 'name': 'Paid Quiz'},
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = FakeServer();
    outcome = _paid;
    sheets = [];
    result = null;
  });

  Future<void> pumpHost(WidgetTester tester, {bool registered = false}) async {
    final api = ApiClient(
      readToken: () => 't',
      dio: Dio(
        BaseOptions(baseUrl: 'http://x/api/v1', validateStatus: (_) => true),
      )..httpClientAdapter = server,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          apiProvider.overrideWithValue(api),
          verifyBackoffProvider.overrideWithValue(const [
            Duration.zero,
            Duration.zero,
          ]),
          checkoutProvider.overrideWithValue((options) async {
            sheets.add(options);
            return outcome;
          }),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, r, _) {
                ref = r;
                return TextButton(
                  onPressed: () async {
                    result = await startRegistration(
                      context,
                      r,
                      detail,
                      alreadyRegistered: registered,
                    );
                  },
                  child: const Text('go'),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('register -> pay -> verify -> confirmed', (tester) async {
    await pumpHost(tester);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(sheets.single['amount'], 11800);
    expect(sheets.single['order_id'], 'order_1');
    expect(server.verifyBody!['razorpay_signature'], 'sig_1');
    expect(find.text("You're in!"), findsOneWidget);
    expect(find.textContaining('SRN123'), findsOneWidget);
    expect(PendingPayment.load(prefs), isNull);
  });

  testWidgets('cancelled sheet: says so, never verifies', (tester) async {
    outcome = const CheckoutNotPaid('Payment cancelled. You can pay again.');
    await pumpHost(tester);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(find.textContaining('Payment cancelled'), findsOneWidget);
    expect(server.count('verify'), 0);
    expect(result, false);
    expect(PendingPayment.load(prefs), isNull);
  });

  testWidgets('one network drop during verify is retried silently', (
    tester,
  ) async {
    server.verify = ['net', 200];
    await pumpHost(tester);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(server.count('verify'), 2);
    expect(find.text("You're in!"), findsOneWidget);
  });

  testWidgets('verify keeps failing: kept, told not to pay again, recovered', (
    tester,
  ) async {
    server.verify = ['net'];
    await pumpHost(tester);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(server.count('verify'), 3);
    expect(find.textContaining('do NOT pay again'), findsOneWidget);
    expect(PendingPayment.load(prefs)!.paymentUuid, 'pay-1');

    // Next time (app restart / Pay again): confirm, do not charge again.
    server.verify = [200];
    server.calls.clear();
    sheets.clear();
    await tester.pumpWidget(const SizedBox());
    await pumpHost(tester, registered: true);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(sheets, isEmpty, reason: 'checkout must not open again');
    expect(server.count('/pay '), 0);
    expect(server.count('verify'), 1);
    expect(find.text("You're in!"), findsOneWidget);
    expect(PendingPayment.load(prefs), isNull);
  });

  testWidgets('server rejects the signature: error shown, proof dropped', (
    tester,
  ) async {
    server.verify = [422];
    await pumpHost(tester);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(find.textContaining('verification failed'), findsOneWidget);
    expect(PendingPayment.load(prefs), isNull);
    expect(result, false);
  });

  testWidgets('another user never confirms my pending payment', (tester) async {
    await const PendingPayment(
      userId: '999',
      contestUuid: 'c1',
      paymentUuid: 'p',
      orderId: 'o',
      paymentId: 'i',
      signature: 's',
    ).save(prefs);
    await pumpHost(tester);
    expect(await ref.read(retryPendingPaymentProvider)(), isNull);
    expect(server.calls, isEmpty);
  });

  testWidgets('already paid (bypass/sandbox) skips the sheet', (tester) async {
    server.bypassPaid = true;
    await pumpHost(tester, registered: true);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(sheets, isEmpty);
    expect(find.text("You're in!"), findsOneWidget);
  });

  testWidgets('gateway misconfigured: the reason is shown', (tester) async {
    server.payError = 'Authentication failed';
    await pumpHost(tester, registered: true);
    await tester.tap(find.text('go'));
    await settle(tester);

    expect(find.textContaining('Authentication failed'), findsOneWidget);
    expect(sheets, isEmpty);
  });
}
