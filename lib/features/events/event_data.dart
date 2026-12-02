import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/config/env.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../contests/data/contest_repository.dart' show PayResult;

/// One event as the list shows it. Mirrors the website's event card.
class EventCardData {
  const EventCardData({
    required this.uuid,
    required this.title,
    this.excerpt,
    this.banner,
    this.startsAt,
    this.endsAt,
    this.isOnline = false,
    this.venue,
    this.onlineUrl,
    this.feeLabel = 'Free',
    this.isPaid = false,
    this.spotsLeft,
    this.status = 'open',
  });

  factory EventCardData.fromJson(Map<String, dynamic> j) => EventCardData(
    uuid: asStr(j['uuid']) ?? '',
    title: asStr(j['title']) ?? 'Event',
    excerpt: asStr(j['excerpt']),
    banner: Env.media(asStr(j['banner_url'])),
    startsAt: DateTime.tryParse(asStr(j['starts_at']) ?? '')?.toLocal(),
    endsAt: DateTime.tryParse(asStr(j['ends_at']) ?? '')?.toLocal(),
    isOnline: asBool(j['is_online']),
    venue: asStr(j['venue']),
    onlineUrl: asStr(j['online_url']),
    feeLabel: asStr(j['fee_label']) ?? 'Free',
    isPaid: asStr(j['fee_type']) == 'paid',
    spotsLeft: asInt(j['spots_left']),
    status: asStr(j['status']) ?? 'open',
  );

  final String uuid;
  final String title;
  final String? excerpt;
  final String? banner;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isOnline;
  final String? venue;
  final String? onlineUrl;
  final String feeLabel;
  final bool isPaid;

  /// Null means unlimited seats.
  final int? spotsLeft;

  /// open | closed | full
  final String status;

  String get placeLabel =>
      isOnline ? 'Online' : (venue ?? 'Venue to be announced');

  /// Start time, with the end time when it is the same day.
  String get timeLabel {
    final s = startsAt;
    if (s == null) return '—';
    final f = DateFormat('h:mm a');
    final e = endsAt;
    final sameDay =
        e != null && s.year == e.year && s.month == e.month && s.day == e.day;
    return sameDay ? '${f.format(s)} - ${f.format(e)}' : f.format(s);
  }

  String get dateLabel => startsAt == null
      ? 'Date to be announced'
      : DateFormat('d MMMM y').format(startsAt!);

  String get seatsLabel => spotsLeft == null
      ? 'Unlimited seats'
      : (spotsLeft! > 0 ? '$spotsLeft spot(s) left' : 'Fully booked');
}

class EventDetailData {
  const EventDetailData({
    required this.card,
    this.overview,
    this.highlights = const [],
    this.attendFor = const [],
    this.closingNote,
    this.hero,
    this.registrationStatus,
    this.paymentPending = false,
    this.hasCertificate = false,
    this.canRegister = false,
    this.blockReason,
    this.gateways = const [],
  });

  factory EventDetailData.fromJson(Map<String, dynamic> j) {
    final reg = asMap(j['registration']);
    return EventDetailData(
      card: EventCardData.fromJson(j),
      overview: asStr(j['overview_html']),
      highlights: _strings(j['highlights']),
      attendFor: _strings(j['attend_for']),
      closingNote: asStr(j['closing_note']),
      hero: Env.media(asStr(j['hero_url'])),
      registrationStatus: asStr(reg['status']),
      paymentPending: asStr(reg['payment_status']) == 'pending',
      hasCertificate: asBool(reg['has_certificate']),
      canRegister: asBool(j['can_register']),
      blockReason: asStr(j['block_reason']),
      gateways: [
        for (final g in asMapList(asMap(j['fee'])['gateways']))
          ?asStr(g['code']),
      ],
    );
  }

  static List<String> _strings(Object? raw) => [
    if (raw is List)
      for (final v in raw)
        if (v is String && v.trim().isNotEmpty) v.trim(),
  ];

  final EventCardData card;
  final String? overview;
  final List<String> highlights;
  final List<String> attendFor;
  final String? closingNote;
  final String? hero;

  /// registered | pending_payment | cancelled, or null when not registered.
  final String? registrationStatus;
  final bool paymentPending;
  final bool hasCertificate;
  final bool canRegister;
  final String? blockReason;

  /// Payment methods the server has switched on.
  final List<String> gateways;

  bool get isRegistered => registrationStatus == 'registered';
  bool get needsPayment =>
      !isRegistered && registrationStatus != 'cancelled' && paymentPending;
}

class EventPage {
  const EventPage(this.items, this.lastPage);
  final List<EventCardData> items;
  final int lastPage;
}

class EventRepository {
  EventRepository(this._api);
  final ApiClient _api;

  /// [when] is `upcoming` or `past`; null means every event, soonest first.
  Future<EventPage> list({int page = 1, String? when, String? q}) async {
    final r = await _api.get(
      '/events',
      query: {
        'page': page,
        'per_page': 12,
        'when': ?when,
        if (q != null && q.isNotEmpty) 'q': q,
      },
    );
    return EventPage([
      for (final j in asMapList(r.data['events'])) EventCardData.fromJson(j),
    ], asInt((r.meta ?? const {})['last_page']) ?? 1);
  }

  Future<EventDetailData> detail(String uuid) async =>
      EventDetailData.fromJson((await _api.get('/events/$uuid')).data);

  /// Returns (message, needsPayment).
  Future<(String, bool)> register(String uuid) async {
    final r = await _api.post('/events/$uuid/register');
    return (r.message, asBool(r.data['needs_payment']));
  }

  Future<PayResult> pay(String uuid, String gateway) async {
    final r = await _api.post('/events/$uuid/pay', body: {'gateway': gateway});
    final p = asMap(r.data['payment']);
    return PayResult(
      message: r.message,
      paid: asBool(p['paid']),
      paymentUuid: asStr(p['uuid']) ?? '',
      gatewayPayload: asMap(p['gateway_payload']),
    );
  }
}

final eventRepoProvider = Provider<EventRepository>(
  (ref) => EventRepository(ref.watch(apiProvider)),
);

final eventDetailProvider = FutureProvider.autoDispose
    .family<EventDetailData, String>(
      (ref, uuid) => ref.watch(eventRepoProvider).detail(uuid),
      retry: (_, _) => null,
    );

/// The three "Related event" cards under an event, as the website picks them.
final relatedEventsProvider = FutureProvider.autoDispose
    .family<List<EventCardData>, String>((ref, uuid) async {
      final page = await ref.watch(eventRepoProvider).list();
      return page.items.where((e) => e.uuid != uuid).take(3).toList();
    }, retry: (_, _) => null);
