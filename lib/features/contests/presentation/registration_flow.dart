import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/pip.dart';
import '../../../core/feedback.dart';
import '../../../core/theme.dart';
import '../../../core/widgets.dart';
import '../../home/data/dashboard.dart';
import '../data/contest_models.dart';
import '../data/contest_repository.dart';
import '../data/payment_guard.dart';

void _toast(BuildContext context, String m, {bool error = false}) =>
    showToast(context, m, error: error);

/// Register (S4) -> pay if needed -> confirmation. Returns true when the
/// registration ends up confirmed. The server decides fees, GST, eligibility;
/// the app only displays what it returns.
Future<bool> startRegistration(
  BuildContext context,
  WidgetRef ref,
  ContestDetail detail, {
  required bool alreadyRegistered,
}) async {
  final uuid = detail.summary.uuid;
  if (uuid == null) return false;
  final repo = ref.read(contestRepoProvider);
  try {
    // Money already taken earlier but not yet confirmed: confirm, never charge again.
    final recovered = await ref.read(retryPendingPaymentProvider)();
    if (recovered != null) {
      if (context.mounted) await _success(context, recovered, null);
      _refresh(ref, uuid);
      return true;
    }
    String? srn;
    var needsPayment = alreadyRegistered;
    if (!alreadyRegistered) {
      int? cat;
      if (detail.categoryOptions.length == 1) {
        cat = detail.categoryOptions.first.$1;
      } else if (detail.categoryOptions.length > 1) {
        if (!context.mounted) return false;
        cat = await _pickCategory(context, detail.categoryOptions);
        if (cat == null) return false;
      }
      final r = await repo.register(uuid, categoryId: cat);
      srn = r.srn;
      needsPayment = r.needsPayment;
      if (!needsPayment) {
        if (context.mounted) await _success(context, r.message, srn);
        _refresh(ref, uuid);
        return true;
      }
    }
    if (!context.mounted) return false;
    final pay = await repo.pay(uuid);
    srn ??= pay.srn;
    if (pay.paid) {
      if (context.mounted) await _success(context, pay.message, srn);
      _refresh(ref, uuid);
      return true;
    }
    // Live gateway: open Razorpay checkout, then verify on the server.
    final msg = await payThroughGateway(
      ref,
      pay: pay,
      description: detail.summary.name,
      subjectUuid: uuid,
      onNotPaid: (reason) {
        if (context.mounted) _toast(context, reason);
      },
    );
    if (msg == null) {
      _refresh(ref, uuid);
      return false;
    }
    if (context.mounted) await _success(context, msg, srn);
    _refresh(ref, uuid);
    return true;
  } on ApiException catch (e) {
    if (context.mounted) {
      _toast(
        context,
        e.firstError('gateway') ?? e.firstError('contest') ?? e.friendly,
        error: true,
      );
    }
    _refresh(ref, uuid);
    return false;
  }
}

void _refresh(WidgetRef ref, String uuid) {
  ref.invalidate(contestDetailProvider(uuid));
  ref.read(dashboardProvider.notifier).refresh();
}

Future<int?> _pickCategory(BuildContext context, List<(int, String)> opts) =>
    showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Choose your category',
                  style: PtgText.display(21, weight: 700),
                ),
              ),
            ),
            for (final o in opts)
              ListTile(
                title: Text(o.$2, style: PtgText.body(16, weight: 800)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(c, o.$1),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

/// The same celebration for an event registration (no SRN there).
Future<void> showPaymentSuccess(BuildContext context, String message) =>
    _success(context, message, null);

Future<void> _success(BuildContext context, String message, String? srn) {
  Haptics.success();
  return showDialog<void>(
    context: context,
    builder: (_) => _SuccessDialog(message: message, srn: srn),
  );
}

class _SuccessDialog extends StatefulWidget {
  const _SuccessDialog({required this.message, this.srn});
  final String message;
  final String? srn;

  @override
  State<_SuccessDialog> createState() => _SuccessDialogState();
}

class _SuccessDialogState extends State<_SuccessDialog> {
  final _pip = PipController()..mood = PipMood.cheer;
  final _confetti = GlobalKey<ConfettiBurstState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _confetti.currentState?.fire(origin: const Offset(.5, .3)),
    );
  }

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Pip(controller: _pip, size: 140),
              Text("You're in!", style: PtgText.display(28, weight: 700)),
              const SizedBox(height: 8),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: PtgText.body(15, color: Ptg.muted),
              ),
              if (widget.srn != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Ptg.tintTeal,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'SRN  ${widget.srn}',
                    style: PtgText.body(15, weight: 800, color: Ptg.tealDark),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              ChunkyButton(
                label: 'Done',
                height: 50,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Positioned.fill(child: ConfettiBurst(key: _confetti)),
      ],
    ),
  );
}
