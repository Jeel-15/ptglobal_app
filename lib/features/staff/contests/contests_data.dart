import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class ContestCounts {
  const ContestCounts([this._j = const {}]);
  final Map<String, dynamic> _j;
  int of(String key) => asInt(_j[key]) ?? 0;
}

/// What this login may do to a contest (the website's contest.edit / delete).
class ContestCan {
  const ContestCan({this.add = false, this.edit = false, this.delete = false});
  factory ContestCan.fromJson(Map<String, dynamic> j) => ContestCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class ContestRow {
  const ContestRow({
    required this.id,
    required this.name,
    this.code,
    this.typeLabel = '',
    this.audienceLabel = '',
    this.feeLabel = '',
    this.lifecycle = 'draft',
    this.lifecycleLabel = '',
    this.window = '',
  });

  factory ContestRow.fromJson(Map<String, dynamic> j) => ContestRow(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? '—',
    code: asStr(j['code']),
    typeLabel: asStr(j['type_label']) ?? '',
    audienceLabel: asStr(j['audience_label']) ?? '',
    feeLabel: asStr(j['fee_label']) ?? '',
    lifecycle: asStr(j['lifecycle']) ?? 'draft',
    lifecycleLabel: asStr(j['lifecycle_label']) ?? '',
    window: asStr(j['window']) ?? '',
  );

  final int id;
  final String name;
  final String? code;
  final String typeLabel;
  final String audienceLabel;
  final String feeLabel;

  /// `draft`, `open` or `closed` (the website's keys).
  final String lifecycle;
  final String lifecycleLabel;
  final String window;
}

class ContestStats {
  const ContestStats([this._j = const {}]);
  final Map<String, dynamic> _j;
  int n(String key) => asInt(_j[key]) ?? 0;
  double get collected => (_j['collected'] as num?)?.toDouble() ?? 0;
  String get currency => asStr(_j['currency']) ?? '';
}

class ContestDetail {
  const ContestDetail({
    required this.row,
    required this.raw,
    required this.stats,
    required this.can,
    this.tabs = const {},
  });

  factory ContestDetail.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['contest']);
    return ContestDetail(
      row: ContestRow.fromJson(c),
      raw: c,
      stats: ContestStats(asMap(j['stats'])),
      can: ContestCan.fromJson(asMap(j['can'])),
      tabs: {for (final e in asMap(j['tabs']).entries) e.key: asBool(e.value)},
    );
  }

  /// Which tabs (registrations, results, ...) this role may open.
  final Map<String, bool> tabs;
  bool tab(String key) => tabs[key] ?? false;

  final ContestRow row;
  final Map<String, dynamic> raw;
  final ContestStats stats;
  final ContestCan can;

  String text(String key) => asStr(raw[key]) ?? '';
  bool get isUpload => asBool(raw['upload_type']);
  List<String> names(String key) => [
    for (final m in asMapList(raw[key])) asStr(m['name']) ?? '',
  ].where((v) => v.isNotEmpty).toList();
  List<Map<String, dynamic>> get fees => asMapList(raw['fees']);
}

class RegistrationRow {
  const RegistrationRow({
    required this.id,
    required this.student,
    this.email = '',
    this.campus = '',
    this.category = '',
    this.srn,
    this.regStatus = '',
    this.payStatus = '',
    this.payKey = '',
    this.amount = '',
    this.gateway = '',
    this.registeredAt = '',
  });

  factory RegistrationRow.fromJson(Map<String, dynamic> j) => RegistrationRow(
    id: asInt(j['id']) ?? 0,
    student: asStr(j['student']) ?? '—',
    email: asStr(j['email']) ?? '',
    campus: asStr(j['campus']) ?? '',
    category: asStr(j['category']) ?? '',
    srn: asStr(j['srn']),
    regStatus: asStr(j['reg_status']) ?? '',
    payStatus: asStr(j['pay_status']) ?? '',
    payKey: asStr(j['pay_status_key']) ?? '',
    amount: asStr(j['amount']) ?? '',
    gateway: asStr(j['gateway']) ?? '',
    registeredAt: asStr(j['registered_at']) ?? '',
  );

  final int id;
  final String student;
  final String email;
  final String campus;
  final String category;
  final String? srn;
  final String regStatus;
  final String payStatus;
  final String payKey;
  final String amount;
  final String gateway;
  final String registeredAt;

  bool get unpaid => payKey != 'paid' && payKey != 'not_required';
}

class RegistrationFilters {
  const RegistrationFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  RegistrationFilters copy({String? status, String? search}) =>
      RegistrationFilters(
        status: status ?? this.status,
        search: search ?? this.search,
      );
}

class ContestFilters {
  const ContestFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  ContestFilters copy({String? status, String? search}) => ContestFilters(
    status: status ?? this.status,
    search: search ?? this.search,
  );
}

class ContestsRepository {
  ContestsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<ContestRow>> list(ContestFilters f, int page) async {
    final r = await _api.get(
      '/console/contests',
      query: {
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.trim().isNotEmpty) 'search': f.search.trim(),
        'page': page,
        'per_page': 20,
      },
    );
    return PageResult(
      [for (final j in asMapList(r.data['contests'])) ContestRow.fromJson(j)],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': ContestCounts(asMap(r.data['counts'])),
        'statuses': [
          for (final s in asMapList(r.data['statuses']))
            (asStr(s['key']) ?? '', asStr(s['label']) ?? ''),
        ],
        'can': ContestCan.fromJson(asMap(r.data['can'])),
      },
    );
  }

  Future<PageResult<RegistrationRow>> registrations(
    int id,
    RegistrationFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/contests/$id/registrations',
      query: {
        if (f.status.isNotEmpty) 'reg_status': f.status,
        if (f.search.trim().isNotEmpty) 'search': f.search.trim(),
        'page': page,
        'per_page': 20,
      },
    );
    final contest = asMap(r.data['contest']);
    return PageResult(
      [
        for (final j in asMapList(r.data['registrations']))
          RegistrationRow.fromJson(j),
      ],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': ContestCounts(asMap(r.data['counts'])),
        'paid': asBool(contest['paid']),
        'approve': asBool(asMap(r.data['can'])['approve_payment']),
      },
    );
  }

  /// One of the tabs that are plain lists (attempts, submissions, results,
  /// certificates). Rows stay as the server sent them; everything else the
  /// server said (counts, can, published...) goes into `extra`.
  Future<PageResult<Map<String, dynamic>>> entries(
    int id,
    String tab,
    Map<String, dynamic> filters,
    int page,
  ) async {
    final r = await _api.get(
      '/console/contests/$id/$tab',
      query: {...filters, 'page': page, 'per_page': 20},
    );
    return PageResult(
      asMapList(r.data[tab]),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        for (final e in r.data.entries)
          if (e.key != tab) e.key: e.value,
      },
    );
  }

  Future<String> submissionAction(
    int id,
    int submission,
    String action,
  ) async => (await _api.post(
    '/console/contests/$id/submissions/$submission/status',
    body: {'action': action},
  )).message;

  Future<String> setResultsPublished(int id, bool publish) async =>
      (await _api.post(
        '/console/contests/$id/results/${publish ? 'publish' : 'unpublish'}',
      )).message;

  Future<Map<String, dynamic>> attemptDetail(int id, int attempt) async =>
      (await _api.get('/console/contests/$id/attempts/$attempt')).data;

  Future<Map<String, dynamic>> submissionDetail(int id, int s) async =>
      (await _api.get('/console/contests/$id/submissions/$s')).data;

  Future<String> exhibit(int id, int s, Map<String, dynamic> body) async =>
      (await _api.post(
        '/console/contests/$id/submissions/$s/exhibit',
        body: body,
      )).message;

  Future<String> replaceFile(int id, int s, String path, String name) async =>
      (await _api.upload(
        '/console/contests/$id/submissions/$s/replace-file',
        field: 'file',
        filePath: path,
        fileName: name,
      )).message;

  Future<String> blockAttemptCertificate(
    int id,
    int attempt,
    bool blocked,
    String? reason,
  ) async => (await _api.post(
    '/console/contests/$id/attempts/$attempt/certificate-block',
    body: {'blocked': blocked, if (blocked) 'reason': reason},
  )).message;

  Future<String> blockStaffCertificate(
    int id,
    int userId,
    bool blocked,
    String? reason,
  ) async => (await _api.post(
    '/console/contests/$id/staff-certificate-block',
    body: {
      'user_id': userId,
      'blocked': blocked,
      if (blocked) 'reason': reason,
    },
  )).message;

  Future<String> issueStaffCertificates(int id) async =>
      (await _api.post('/console/contests/$id/staff-certificates')).message;

  // ---- Add / Edit contest ----
  Future<Map<String, dynamic>> formOptions() async =>
      (await _api.get('/console/contests/form-options')).data;

  Future<Map<String, dynamic>> contestForm(int id) async =>
      (await _api.get('/console/contests/$id/form')).data;

  Future<List<Map<String, dynamic>>> searchCities(
    String q, {
    List<int> ids = const [],
  }) async => asMapList(
    (await _api.get(
      '/console/contests/form-options/cities',
      query: {if (ids.isEmpty) 'q': q else 'ids': ids.join(',')},
    )).data['cities'],
  );

  Future<List<Map<String, dynamic>>> searchCampuses(
    String kind,
    String q,
  ) async => asMapList(
    (await _api.get(
      '/console/contests/form-options/campuses',
      query: {'kind': kind, 'q': q},
    )).data['campuses'],
  );

  Future<List<Map<String, dynamic>>> searchSemesters(String q) async =>
      asMapList(
        (await _api.get(
          '/console/contests/form-options/semesters',
          query: {'q': q},
        )).data['semesters'],
      );

  /// Add (id null) or save. Fields go as one JSON `data` field, pictures and
  /// documents as files; the website's own rules decide.
  Future<String> saveContest(
    int? id,
    Map<String, dynamic> data,
    Map<String, String> files,
  ) async => (await _api.upload(
    id == null ? '/console/contests' : '/console/contests/$id/update',
    fields: {'data': jsonEncode(data)},
    files: files,
  )).message;

  // ---- Questions of a quiz contest ----
  Future<Map<String, dynamic>> questionsOverview(int id) async =>
      (await _api.get('/console/contests/$id/questions')).data;

  Future<List<Map<String, dynamic>>> attachedQuestions(
    int id,
    int level,
  ) async => asMapList(
    (await _api.get(
      '/console/contests/$id/questions/attached',
      query: {'quiz_level_id': level},
    )).data['questions'],
  );

  Future<Map<String, dynamic>> questionDetail(int id, int questionId) async =>
      (await _api.get('/console/contests/$id/questions/$questionId')).data;

  Future<PageResult<Map<String, dynamic>>> bankQuestions(
    int id,
    int level,
    String search,
    Map<String, dynamic> filters,
    int page,
  ) async {
    final r = await _api.get(
      '/console/contests/$id/questions/bank',
      query: {
        'quiz_level_id': level,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        ...filters,
        'page': page,
        'per_page': 25,
      },
    );
    return PageResult(
      asMapList(r.data['questions']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {'total': asInt((r.meta ?? const {})['total']) ?? 0},
    );
  }

  /// The bank's filter lists; each follows what is chosen above it.
  Future<Map<String, dynamic>> bankFilterOptions(
    int id,
    Map<String, dynamic> chosen,
  ) async => (await _api.get(
    '/console/contests/$id/questions/filter-options',
    query: chosen,
  )).data;

  Future<String> attachQuestions(int id, int level, List<int> ids) async =>
      (await _api.post(
        '/console/contests/$id/questions/attach',
        body: {'quiz_level_id': level, 'question_ids': ids},
      )).message;

  Future<String> detachQuestion(int id, int rowId) async => (await _api.post(
    '/console/contests/$id/questions/detach',
    body: {'id': rowId},
  )).message;

  Future<String> saveLevelSettings(
    int id,
    int level,
    Map<String, dynamic> body,
  ) async => (await _api.put(
    '/console/contests/$id/questions/levels/$level/settings',
    body: body,
  )).message;

  // ---- Jury of an upload contest ----
  /// The juror's own contests with how many entries are theirs / scored.
  Future<Map<String, dynamic>> juryDesk() async =>
      (await _api.get('/console/jury/desk')).data;

  String _jury(int id, [String rest = '']) => '/console/contests/$id/jury$rest';

  Future<Map<String, dynamic>> juryOverview(int id) async =>
      (await _api.get(_jury(id))).data;

  Future<String> saveJuryMode(int id, String mode) async =>
      (await _api.post(_jury(id, '/mode'), body: {'jury_mode': mode})).message;

  Future<String> saveRubric(int id, List<Map<String, dynamic>> rows) async =>
      (await _api.put(_jury(id, '/rubric'), body: {'rubric': rows})).message;

  Future<List<Map<String, dynamic>>> juryPool(int id) async =>
      asMapList((await _api.get(_jury(id, '/pool'))).data['members']);

  Future<List<Map<String, dynamic>>> eligibleJurors(int id, String q) async =>
      asMapList(
        (await _api.get(
          _jury(id, '/eligible'),
          query: {if (q.isNotEmpty) 'q': q},
        )).data['jurors'],
      );

  Future<String> addJuror(int id, int userId) async =>
      (await _api.post(_jury(id, '/pool'), body: {'user_id': userId})).message;

  Future<PageResult<Map<String, dynamic>>> juryEntries(
    int id,
    String status,
    bool mine,
    int page,
  ) async {
    final r = await _api.get(
      _jury(id, '/entries'),
      query: {
        'page': page,
        if (status.isNotEmpty) 'status': status,
        if (mine) 'mine': 1,
      },
    );
    return PageResult(
      asMapList(r.data['entries']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {'pool': asMapList(r.data['pool'])},
    );
  }

  Future<String> assignJuror(int id, Map<String, dynamic> body) async =>
      (await _api.post(_jury(id, '/assign'), body: body)).message;

  Future<List<Map<String, dynamic>>> juryModeration(int id) async =>
      asMapList((await _api.get(_jury(id, '/moderation'))).data['items']);

  Future<String> resolveModeration(int id, int itemId, String action) async =>
      (await _api.post(
        _jury(id, '/moderation/resolve'),
        body: {'id': itemId, 'action': action},
      )).message;

  Future<String> suspendStudent(
    int id,
    int student,
    bool suspend,
    String reason,
  ) async => (await _api.post(
    _jury(id, '/students/$student/suspend'),
    body: {'suspend': suspend, 'reason': reason},
  )).message;

  Future<Map<String, dynamic>> juryResults(int id) async =>
      (await _api.get(_jury(id, '/results'))).data;

  Future<String> publishJury(int id) async =>
      (await _api.post(_jury(id, '/publish'))).message;

  Future<Map<String, dynamic>> scoreSheet(int id, int submission) async =>
      (await _api.get(_jury(id, '/entries/$submission/score'))).data;

  Future<String> saveScore(
    int id,
    int submission,
    Map<String, dynamic> body,
  ) async => (await _api.post(
    _jury(id, '/entries/$submission/score'),
    body: body,
  )).message;

  Future<Map<String, dynamic>> ceremony(int id) async =>
      (await _api.get('/console/contests/$id/ceremony')).data;

  Future<String> saveCeremony(
    int id,
    Map<String, dynamic> fields,
    Map<String, String> files,
  ) async => (await _api.upload(
    '/console/contests/$id/ceremony',
    fields: fields,
    files: files,
  )).message;

  Future<String> approvePaid(int id, List<int> ids) async => (await _api.post(
    '/console/contests/$id/registrations/approve-paid',
    body: {'registration_ids': ids},
  )).message;

  Future<ContestDetail> detail(int id) async =>
      ContestDetail.fromJson((await _api.get('/console/contests/$id')).data);

  Future<String> setStatus(int id, String status) async => (await _api.put(
    '/console/contests/$id/status',
    body: {'lifecycle_status': status},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/contests/$id')).message;
}

final contestsRepoProvider = Provider<ContestsRepository>(
  (ref) => ContestsRepository(ref.watch(apiProvider)),
);

final contestDetailProvider = FutureProvider.autoDispose
    .family<ContestDetail, int>(
      (ref, id) => ref.watch(contestsRepoProvider).detail(id),
      retry: (_, _) => null,
    );

final contestAttemptProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (int, int)>(
      (ref, k) => ref.watch(contestsRepoProvider).attemptDetail(k.$1, k.$2),
      retry: (_, _) => null,
    );

final contestSubmissionProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (int, int)>(
      (ref, k) => ref.watch(contestsRepoProvider).submissionDetail(k.$1, k.$2),
      retry: (_, _) => null,
    );

final contestCeremonyProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).ceremony(id),
      retry: (_, _) => null,
    );

final contestJuryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).juryOverview(id),
      retry: (_, _) => null,
    );

final juryDeskProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(contestsRepoProvider).juryDesk(),
  retry: (_, _) => null,
);

final contestScoreSheetProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (int, int)>(
      (ref, k) => ref.watch(contestsRepoProvider).scoreSheet(k.$1, k.$2),
      retry: (_, _) => null,
    );

final contestJuryResultsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).juryResults(id),
      retry: (_, _) => null,
    );

final contestJuryPoolProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).juryPool(id),
      retry: (_, _) => null,
    );

final contestJuryModerationProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).juryModeration(id),
      retry: (_, _) => null,
    );

final contestQuestionsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).questionsOverview(id),
      retry: (_, _) => null,
    );

final contestAttachedProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, (int, int)>(
      (ref, k) => ref.watch(contestsRepoProvider).attachedQuestions(k.$1, k.$2),
      retry: (_, _) => null,
    );

final contestQuestionProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, (int, int)>(
      (ref, k) => ref.watch(contestsRepoProvider).questionDetail(k.$1, k.$2),
      retry: (_, _) => null,
    );

final contestFormOptionsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref.watch(contestsRepoProvider).formOptions(),
      retry: (_, _) => null,
    );

final contestFormProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestsRepoProvider).contestForm(id),
      retry: (_, _) => null,
    );
