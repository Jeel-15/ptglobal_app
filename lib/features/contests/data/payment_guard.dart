import 'dart:async';
import 'dart:convert';

import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import 'contest_repository.dart';

/// Money safety net around the Razorpay checkout.
///
/// Once Razorpay says "success" the student has paid. If confirming that with
/// our server fails (network drop, server hiccup) the proof must not be lost:
/// it is saved on the device, retried, and the student is told not to pay
/// again. The server's verify call is idempotent, so retrying is safe.

/// What happened in the gateway sheet.
sealed class CheckoutOutcome {
  const CheckoutOutcome();
}

class CheckoutPaid extends CheckoutOutcome {
  const CheckoutPaid({
    required this.orderId,
    required this.paymentId,
    required this.signature,
  });
  final String orderId;
  final String paymentId;
  final String signature;
}

/// Cancelled, failed, or handed to an external wallet: nothing to confirm.
class CheckoutNotPaid extends CheckoutOutcome {
  const CheckoutNotPaid(this.message);
  final String message;
}

typedef Checkout =
    Future<CheckoutOutcome> Function(Map<String, dynamic> options);

Future<CheckoutOutcome> _razorpayCheckout(Map<String, dynamic> options) {
  final done = _Once<CheckoutOutcome>();
  final rz = Razorpay();
  void finish(CheckoutOutcome o) {
    if (done.complete(o)) rz.clear();
  }

  rz.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
    finish(
      CheckoutPaid(
        orderId: r.orderId ?? '',
        paymentId: r.paymentId ?? '',
        signature: r.signature ?? '',
      ),
    );
  });
  rz.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
    finish(
      CheckoutNotPaid(
        r.code == Razorpay.PAYMENT_CANCELLED
            ? 'Payment cancelled. You can pay again any time.'
            : 'Payment did not go through. Nothing was confirmed; please try again.',
      ),
    );
  });
  // Without this the button would spin forever: no success/error follows.
  rz.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {
    finish(
      CheckoutNotPaid(
        'Finish the payment in ${r.walletName ?? 'your wallet'}, then reopen this page.',
      ),
    );
  });
  try {
    rz.open(options);
  } catch (_) {
    finish(const CheckoutNotPaid('Could not open the payment screen.'));
  }
  return done.future;
}

class _Once<T> {
  final _c = Completer<T>();
  Future<T> get future => _c.future;
  bool complete(T v) {
    if (_c.isCompleted) return false;
    _c.complete(v);
    return true;
  }
}

/// Overridable in tests.
final checkoutProvider = Provider<Checkout>((_) => _razorpayCheckout);

/// Waits between verify attempts (overridable in tests).
final verifyBackoffProvider = Provider<List<Duration>>(
  (_) => const [Duration(seconds: 2), Duration(seconds: 4)],
);

const paymentPendingMessage =
    'Payment received. We could not confirm it yet - we will retry '
    'automatically. Please do NOT pay again.';

class PendingPayment {
  const PendingPayment({
    required this.userId,
    required this.contestUuid,
    required this.paymentUuid,
    required this.orderId,
    required this.paymentId,
    required this.signature,
  });

  final String userId;
  final String contestUuid;
  final String paymentUuid;
  final String orderId;
  final String paymentId;
  final String signature;

  static const _key = 'pay.unconfirmed';

  static PendingPayment? load(SharedPreferences p) {
    try {
      final raw = p.getString(_key);
      if (raw == null) return null;
      final j = asMap(jsonDecode(raw));
      return PendingPayment(
        userId: asStr(j['user']) ?? '',
        contestUuid: asStr(j['contest']) ?? '',
        paymentUuid: asStr(j['payment']) ?? '',
        orderId: asStr(j['order']) ?? '',
        paymentId: asStr(j['pid']) ?? '',
        signature: asStr(j['sig']) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(SharedPreferences p) => p.setString(
    _key,
    jsonEncode({
      'user': userId,
      'contest': contestUuid,
      'payment': paymentUuid,
      'order': orderId,
      'pid': paymentId,
      'sig': signature,
    }),
  );

  static Future<void> clear(SharedPreferences p) => p.remove(_key);
}

/// Confirms [pending] with the server, retrying passing failures. Returns the
/// server's success message. The saved proof is removed on success, or when
/// the server definitively rejects it; otherwise it stays for the next try.
Future<String> confirmPayment(Ref ref, PendingPayment pending) async {
  final prefs = ref.read(prefsProvider);
  final repo = ref.read(contestRepoProvider);
  final waits = ref.read(verifyBackoffProvider);
  await pending.save(prefs);
  for (var attempt = 0; ; attempt++) {
    try {
      final msg = await repo.verifyRazorpay(
        paymentUuid: pending.paymentUuid,
        orderId: pending.orderId,
        paymentId: pending.paymentId,
        signature: pending.signature,
      );
      await PendingPayment.clear(prefs);
      return msg;
    } on ApiException catch (e) {
      final passing =
          e.kind == ApiErrorKind.network ||
          e.kind == ApiErrorKind.timeout ||
          e.kind == ApiErrorKind.server ||
          e.kind == ApiErrorKind.throttled ||
          e.kind == ApiErrorKind.unauthenticated;
      if (!passing) {
        await PendingPayment.clear(prefs);
        rethrow;
      }
      if (attempt >= waits.length) {
        // `unknown` so `friendly` shows this text, not a generic network one.
        throw ApiException(
          kind: ApiErrorKind.unknown,
          status: e.status,
          message: paymentPendingMessage,
          code: 'payment_unconfirmed',
        );
      }
      await Future<void>.delayed(waits[attempt]);
    }
  }
}

/// Retry a payment that could not be confirmed earlier (app start, or when
/// the student presses Pay again). Null = nothing was pending for this user.
final retryPendingPaymentProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    final pending = PendingPayment.load(ref.read(prefsProvider));
    final userId = '${ref.read(sessionProvider).user?.id ?? ''}';
    if (pending == null || pending.userId != userId) return null;
    return confirmPayment(ref, pending);
  },
);

final confirmPaymentProvider =
    Provider<Future<String> Function(PendingPayment)>(
      (ref) =>
          (p) => confirmPayment(ref, p),
    );

/// The one place that turns a payment the server just created into money:
/// opens the Razorpay sheet, then confirms with the server (saving the proof
/// first, see [confirmPayment]). Returns the server's success message, or null
/// when nothing was paid (the reason goes to [onNotPaid]). Contest, event and
/// any later payment all use this, so they cannot drift apart.
Future<String?> payThroughGateway(
  WidgetRef ref, {
  required PayResult pay,
  required String description,
  required String subjectUuid,
  required void Function(String reason) onNotPaid,
}) async {
  final g = pay.gatewayPayload;
  final user = ref.read(sessionProvider).user;
  final outcome = await ref.read(checkoutProvider)({
    'key': asStr(g['key']) ?? '',
    'order_id': asStr(g['order_id']) ?? '',
    'amount': asInt(g['amount']) ?? 0,
    'currency': asStr(g['currency']) ?? 'INR',
    'name': 'PTGLOBALEDU',
    'description': description,
    'prefill': {'email': ?user?.email, 'contact': ?user?.phone},
    'theme': {'color': '#019FA2'},
  });
  switch (outcome) {
    case CheckoutNotPaid(:final message):
      onNotPaid(message);
      return null;
    case CheckoutPaid():
      return ref.read(confirmPaymentProvider)(
        PendingPayment(
          userId: '${user?.id ?? ''}',
          contestUuid: subjectUuid,
          paymentUuid: pay.paymentUuid,
          orderId: outcome.orderId,
          paymentId: outcome.paymentId,
          signature: outcome.signature,
        ),
      );
  }
}
