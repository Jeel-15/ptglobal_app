import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/storage/api_cache.dart';
import '../../../core/util/json.dart';
import 'contest_models.dart';

class ContestPage {
  const ContestPage(this.items, {required this.page, required this.lastPage});
  final List<ContestSummary> items;
  final int page;
  final int lastPage;
  bool get hasMore => page < lastPage;

  Map<String, dynamic> toCache() => {
    'page': page,
    'last': lastPage,
    'items': [
      for (final c in items)
        {
          'id': c.id,
          'uuid': c.uuid,
          'slug': c.slug,
          'name': c.name,
          'type': c.type,
          'type_label': c.typeLabel,
          'audience_label': c.audienceLabel,
          'fee_type': c.feeType,
          'fee_label': c.feeLabel,
          'short_description': c.shortDescription,
          'image_url': c.imageUrl,
          'register_by': c.registerBy,
          'date_range': c.dateRange,
          'days_left': c.daysLeft,
          'status_key': c.statusKey,
          'status_label': c.statusLabel,
          'action_label': c.actionLabel,
          'registration_open': c.registrationOpen,
          'registrations_count': c.registrationsCount,
        },
    ],
  };

  factory ContestPage.fromCache(Map<String, dynamic> m) => ContestPage(
    [for (final j in asMapList(m['items'])) ContestSummary.fromJson(j)],
    page: asInt(m['page']) ?? 1,
    lastPage: asInt(m['last']) ?? 1,
  );
}

/// S3 - Contests (read side).
class ContestRepository {
  ContestRepository(this._api, this._cache);
  final ApiClient _api;
  final ApiCache _cache;

  static const pageSize = 12;
  static String _cacheKey(String? type) => 'contests:p1:${type ?? 'all'}';

  /// Instant (disk) copy of page 1 for the unfiltered list, or null.
  ContestPage? cachedFirstPage({String? type}) {
    final m = _cache.read(_cacheKey(type));
    return m == null ? null : ContestPage.fromCache(m);
  }

  Future<ContestPage> list({
    int page = 1,
    String q = '',
    String? type,
    String? audience,
    String? fee,
    String sort = 'new',
    CancelToken? cancel,
  }) async {
    final r = await _api.get(
      '/contests',
      query: {
        'page': page,
        'per_page': pageSize,
        'sort': sort,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'type[]': ?type,
        'audience[]': ?audience,
        'fee[]': ?fee,
      },
      cancel: cancel,
    );
    final meta = r.meta ?? const {};
    final result = ContestPage(
      [
        for (final j in asMapList(r.data['contests']))
          ContestSummary.fromJson(j),
      ],
      page: asInt(meta['current_page']) ?? page,
      lastPage: asInt(meta['last_page']) ?? 1,
    );
    if (page == 1 &&
        q.trim().isEmpty &&
        sort == 'new' &&
        audience == null &&
        fee == null) {
      unawaited(_cache.write(_cacheKey(type), result.toCache()));
    }
    return result;
  }

  Future<ContestDetail> detail(String uuid) async {
    final r = await _api.get('/contests/$uuid');
    return ContestDetail.fromData(r.data);
  }

  /// Dashboard rows only carry the numeric id/slug; find the uuid.
  Future<String> resolveUuid(ContestSummary c) async {
    if (c.uuid != null) return c.uuid!;
    // Rows from the dashboard / related lists only carry id or slug. Page the
    // (small) public list until it matches; the name is not trusted for search.
    for (var page = 1; page <= 6; page++) {
      final r = await _api.get(
        '/contests',
        query: {'per_page': 50, 'page': page},
      );
      for (final j in asMapList(r.data['contests'])) {
        if ((c.id != 0 && asInt(j['id']) == c.id) ||
            (c.slug.isNotEmpty && asStr(j['slug']) == c.slug)) {
          final u = asStr(j['uuid']);
          if (u != null) return u;
        }
      }
      final last = asInt(r.meta?['last_page']) ?? 1;
      if (page >= last) break;
    }
    throw ApiException(
      kind: ApiErrorKind.notFound,
      message: 'This contest is not available right now.',
    );
  }
}

final contestRepoProvider = Provider<ContestRepository>(
  (ref) => ContestRepository(ref.watch(apiProvider), ref.watch(cacheProvider)),
);

// ------------------------------------------------------------- list state

class ContestListState {
  const ContestListState({
    this.items = const [],
    this.page = 0,
    this.hasMore = true,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.stale = false,
    this.query = '',
    this.type,
    this.audience,
    this.fee,
    this.sort = 'new',
  });

  final List<ContestSummary> items;
  final int page;
  final bool hasMore;
  final bool loading; // first page
  final bool loadingMore;
  final ApiException? error;

  /// Showing cached rows while a refresh runs / failed.
  final bool stale;
  final String query;
  final String? type;
  final String? audience;
  final String? fee;
  final String sort;

  int get activeFilters =>
      (audience != null ? 1 : 0) +
      (fee != null ? 1 : 0) +
      (sort != 'new' ? 1 : 0);

  bool get isFiltered => query.isNotEmpty || type != null || activeFilters > 0;

  ContestListState copyWith({
    List<ContestSummary>? items,
    int? page,
    bool? hasMore,
    bool? loading,
    bool? loadingMore,
    Object? error = _keep,
    bool? stale,
    String? query,
    Object? type = _keep,
    Object? audience = _keep,
    Object? fee = _keep,
    String? sort,
  }) => ContestListState(
    items: items ?? this.items,
    page: page ?? this.page,
    hasMore: hasMore ?? this.hasMore,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: identical(error, _keep) ? this.error : error as ApiException?,
    stale: stale ?? this.stale,
    query: query ?? this.query,
    type: identical(type, _keep) ? this.type : type as String?,
    audience: identical(audience, _keep) ? this.audience : audience as String?,
    fee: identical(fee, _keep) ? this.fee : fee as String?,
    sort: sort ?? this.sort,
  );
}

const _keep = Object();

/// Paged list: loads 12 at a time, appends on scroll, cancels superseded
/// searches, shows cached page 1 instantly (stale-while-revalidate).
class ContestListNotifier extends Notifier<ContestListState> {
  CancelToken? _cancel;
  int _gen = 0;

  @override
  ContestListState build() {
    ref.onDispose(() => _cancel?.cancel());
    final cached = ref.read(contestRepoProvider).cachedFirstPage();
    Future.microtask(refresh);
    return cached == null
        ? const ContestListState(loading: true)
        : ContestListState(
            items: cached.items,
            page: cached.page,
            hasMore: cached.hasMore,
            stale: true,
          );
  }

  Future<void> setQuery(String q) {
    if (q.trim() == state.query) return Future.value();
    state = state.copyWith(query: q.trim());
    return refresh();
  }

  Future<void> setFilters({
    String? audience,
    String? fee,
    required String sort,
  }) {
    state = state.copyWith(audience: audience, fee: fee, sort: sort);
    return refresh();
  }

  Future<void> setType(String? t) {
    if (t == state.type) return Future.value();
    state = state.copyWith(type: t);
    return refresh();
  }

  Future<void> refresh() async {
    _cancel?.cancel();
    final token = _cancel = CancelToken();
    final gen = ++_gen;
    final keep = state.items.isNotEmpty && !state.isFiltered;
    state = state.copyWith(
      loading: !keep,
      loadingMore: false,
      error: null,
      items: keep ? null : const [],
    );
    try {
      final p = await ref
          .read(contestRepoProvider)
          .list(
            q: state.query,
            type: state.type,
            audience: state.audience,
            fee: state.fee,
            sort: state.sort,
            cancel: token,
          );
      if (gen != _gen) return;
      state = state.copyWith(
        items: p.items,
        page: p.page,
        hasMore: p.hasMore,
        loading: false,
        stale: false,
      );
    } on DioException {
      // superseded by a newer request
    } on ApiException catch (e) {
      if (gen != _gen) return;
      state = state.copyWith(loading: false, error: e);
    }
  }

  Future<void> loadMore() async {
    final s = state;
    if (s.loading || s.loadingMore || !s.hasMore || s.error != null) return;
    final gen = _gen;
    state = s.copyWith(loadingMore: true);
    try {
      final p = await ref
          .read(contestRepoProvider)
          .list(
            page: s.page + 1,
            q: s.query,
            type: s.type,
            audience: s.audience,
            fee: s.fee,
            sort: s.sort,
          );
      if (gen != _gen) return;
      final seen = {for (final c in s.items) c.id};
      state = state.copyWith(
        items: [...s.items, ...p.items.where((c) => !seen.contains(c.id))],
        page: p.page,
        hasMore: p.hasMore,
        loadingMore: false,
      );
    } on ApiException {
      if (gen != _gen) return;
      state = state.copyWith(loadingMore: false, hasMore: true);
    }
  }
}

final contestListProvider =
    NotifierProvider<ContestListNotifier, ContestListState>(
      ContestListNotifier.new,
    );

final contestDetailProvider = FutureProvider.autoDispose
    .family<ContestDetail, String>(
      (ref, uuid) => ref.watch(contestRepoProvider).detail(uuid),
    );

// -------------------------------------------------- register / pay (S4)

class RegisterResult {
  const RegisterResult({
    required this.message,
    required this.needsPayment,
    this.srn,
    this.totalAmount,
    this.currency,
  });
  final String message;
  final bool needsPayment;
  final String? srn;
  final double? totalAmount;
  final String? currency;
}

class PayResult {
  const PayResult({
    required this.message,
    required this.paid,
    required this.paymentUuid,
    this.gatewayPayload = const {},
    this.srn,
  });
  final String message;
  final bool paid;
  final String paymentUuid;
  final Map<String, dynamic> gatewayPayload;
  final String? srn;
}

extension ContestActions on ContestRepository {
  Future<RegisterResult> register(String uuid, {int? categoryId}) async {
    final r = await _api.post(
      '/contests/$uuid/register',
      body: {'contest_category_id': ?categoryId},
    );
    final reg = asMap(r.data['registration']);
    return RegisterResult(
      message: r.data['message'] is String
          ? r.data['message'] as String
          : r.message,
      needsPayment: asBool(r.data['needs_payment']),
      srn: asStr(r.data['srn']),
      totalAmount: asDouble(reg['total_amount']),
      currency: asStr(reg['currency_code']),
    );
  }

  Future<PayResult> pay(String uuid, {String gateway = 'razorpay'}) async {
    final r = await _api.post(
      '/contests/$uuid/pay',
      body: {'gateway': gateway},
    );
    final p = asMap(r.data['payment']);
    return PayResult(
      message: r.message,
      paid: asBool(p['paid']),
      paymentUuid: asStr(p['uuid']) ?? '',
      gatewayPayload: asMap(p['gateway_payload']),
      srn: asStr(asMap(r.data['registration'])['srn']),
    );
  }

  Future<String> verifyRazorpay({
    required String paymentUuid,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final r = await _api.post(
      '/payments/razorpay/verify',
      body: {
        'payment_uuid': paymentUuid,
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      },
    );
    return r.message;
  }
}
