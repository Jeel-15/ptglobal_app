import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/files.dart';
import '../../core/network/api_exception.dart';
import '../../core/feedback.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../contests/data/payment_guard.dart';
import '../contests/presentation/registration_flow.dart';
import 'event_data.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'events_screen.dart';

/// "Starts in 3 days" for the website's "Event begins in" box.
String? startsIn(DateTime? start, DateTime now) {
  if (start == null || !start.isAfter(now)) return null;
  final d = start.difference(now);
  String n(int v, String unit) => '$v $unit${v == 1 ? '' : 's'}';
  if (d.inDays > 0) return 'Starts in ${n(d.inDays, 'day')}';
  if (d.inHours > 0) return 'Starts in ${n(d.inHours, 'hour')}';
  return 'Starts in ${n(d.inMinutes < 1 ? 1 : d.inMinutes, 'minute')}';
}

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.uuid});
  final String uuid;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailState();
}

class _EventDetailState extends ConsumerState<EventDetailScreen> {
  bool _busy = false;

  void _toast(String m, {bool error = false}) =>
      showToast(context, m, error: error);

  /// Register, then pay when the event has a fee. The server decides the fee
  /// and whether the seat is confirmed.
  Future<void> _join(EventDetailData d) async {
    if (_busy) return;
    setState(() => _busy = true);
    final uuid = widget.uuid;
    final repo = ref.read(eventRepoProvider);
    try {
      // Money already taken earlier but not yet confirmed: never charge again.
      final recovered = await ref.read(retryPendingPaymentProvider)();
      if (recovered != null) {
        if (mounted) await showPaymentSuccess(context, recovered);
        return;
      }
      if (!d.needsPayment) {
        final (message, needsPayment) = await repo.register(uuid);
        if (!needsPayment) {
          if (mounted) await showPaymentSuccess(context, message);
          return;
        }
        ref.invalidate(eventDetailProvider(uuid));
      }
      final gateway = d.gateways.contains('razorpay') || d.gateways.isEmpty
          ? 'razorpay'
          : d.gateways.first;
      final pay = await repo.pay(uuid, gateway);
      if (pay.paid) {
        if (mounted) await showPaymentSuccess(context, pay.message);
        return;
      }
      if (gateway != 'razorpay') {
        _toast('This payment method is available on the website.');
        return;
      }
      final msg = await payThroughGateway(
        ref,
        pay: pay,
        description: d.card.title,
        subjectUuid: uuid,
        onNotPaid: _toast,
      );
      if (msg != null && mounted) await showPaymentSuccess(context, msg);
    } on ApiException catch (e) {
      _toast(
        e.firstError('event') ??
            e.firstError('gateway') ??
            e.firstError('payment') ??
            e.friendly,
        error: true,
      );
    } finally {
      if (mounted) {
        ref.invalidate(eventDetailProvider(uuid));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _certificate() async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await openApiFile(
      ref,
      '/events/${widget.uuid}/certificate',
      'event-certificate-${widget.uuid}.pdf',
    );
    if (error != null) _toast(error, error: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(eventDetailProvider(widget.uuid));
    final d = async.value;
    if (d != null) return _body(d);
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: AsyncView<EventDetailData>(
        value: async,
        data: _body,
        errorText: 'Could not load this event.',
        onRetry: () => ref.invalidate(eventDetailProvider(widget.uuid)),
      ),
    );
  }

  Widget _cta(EventDetailData d) {
    if (!ref.watch(isStudentProvider)) {
      return const BottomNote(
        'Event registration is for students. You can read everything here.',
      );
    }
    if (d.isRegistered) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "You're registered",
            style: PtgText.body(16, weight: 800, color: Ptg.tealDark),
          ),
          if (d.hasCertificate) ...[
            const SizedBox(height: 8),
            ChunkyButton(
              label: 'Download certificate',
              icon: Icons.download_rounded,
              height: 52,
              loading: _busy,
              onPressed: _certificate,
            ),
          ],
        ],
      );
    }
    final (String label, bool enabled) = switch (d) {
      _ when d.needsPayment => ('Complete payment · ${d.card.feeLabel}', true),
      _ when d.registrationStatus == 'cancelled' => (
        'Registration cancelled',
        false,
      ),
      _ when d.card.status == 'full' => ('Event full', false),
      _ when d.card.status == 'closed' => ('Registration closed', false),
      _ when d.canRegister => ('Register · ${d.card.feeLabel}', true),
      _ => (d.blockReason ?? 'Registration not available', false),
    };
    return ChunkyButton(
      label: label,
      height: 52,
      loading: _busy,
      onPressed: enabled ? () => _join(d) : null,
    );
  }

  Widget _body(EventDetailData d) {
    final e = d.card;
    final countdown = startsIn(e.startsAt, DateTime.now());
    final related = ref.watch(relatedEventsProvider(widget.uuid)).value;
    final text = PtgText.body(15.5, weight: 600);
    final s = e.startsAt;
    Widget points(String title, List<String> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title),
        for (final p in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 19,
                    color: Ptg.teal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(p, style: text)),
              ],
            ),
          ),
      ],
    );
    return HeroScaffold(
      heroHeight: 300,
      hero: Poster(
        title: e.title,
        url: d.hero ?? e.banner,
        width: double.infinity,
        height: double.infinity,
        radius: 0,
      ),
      bottom: Material(
        color: Colors.white,
        elevation: 8,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: _cta(d),
          ),
        ),
      ),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              e.isOnline ? 'Online' : 'In person',
              icon: e.isOnline
                  ? Icons.videocam_rounded
                  : Icons.location_on_rounded,
            ),
            Pill(
              e.feeLabel,
              color: e.isPaid ? Ptg.orangeDark : Ptg.tealDark,
              fill: e.isPaid ? Ptg.tintOrange : Ptg.tintTeal,
            ),
            ?statusPill(e),
          ],
        ),
        const SizedBox(height: 10),
        Text(e.title, style: PtgText.display(28, weight: 700)),
        if (countdown != null) ...[
          const SizedBox(height: 6),
          Text(
            countdown,
            style: PtgText.body(15, weight: 800, color: Ptg.orangeDark),
          ),
        ],
        const SizedBox(height: 16),
        InfoGrid(
          tiles: [
            InfoTile(
              icon: Icons.event_rounded,
              label: 'Date',
              value: s == null ? 'To be announced' : e.dateLabel,
            ),
            InfoTile(
              icon: Icons.schedule_rounded,
              label: 'Time',
              value: e.timeLabel,
            ),
            InfoTile(
              icon: e.isOnline
                  ? Icons.videocam_rounded
                  : Icons.location_on_rounded,
              label: 'Place',
              value: e.placeLabel,
            ),
            InfoTile(
              icon: Icons.event_seat_rounded,
              label: 'Seats',
              value: e.seatsLabel,
            ),
          ],
        ),
        // The server only sends the link to a confirmed attendee.
        if (e.onlineUrl != null) ...[
          const SizedBox(height: 12),
          ChunkyButton.secondary(
            label: 'Join online',
            icon: Icons.open_in_new_rounded,
            height: 48,
            onPressed: () => launchUrl(
              Uri.parse(e.onlineUrl!),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
        if (d.overview != null) ...[
          const SectionTitle('About this event'),
          ReadMore(d.overview!, style: text, lines: 6),
        ],
        if (d.highlights.isNotEmpty) points('Key highlights', d.highlights),
        if (d.attendFor.isNotEmpty) points('Who should attend', d.attendFor),
        if (d.closingNote != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Ptg.tintTeal,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(d.closingNote!, style: text),
          ),
        ],
        if (related != null && related.isNotEmpty) ...[
          const SectionTitle('More events'),
          for (final r in related)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: EventTile(event: r),
            ),
        ],
      ],
    );
  }
}
