import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// The tabs of the website's Students page, with their counts.
class StudentCounts {
  const StudentCounts({
    this.all = 0,
    this.pending = 0,
    this.approved = 0,
    this.rejected = 0,
  });

  factory StudentCounts.fromJson(Map<String, dynamic> j) => StudentCounts(
    all: asInt(j['all']) ?? 0,
    pending: asInt(j['pending']) ?? 0,
    approved: asInt(j['approved']) ?? 0,
    rejected: asInt(j['rejected']) ?? 0,
  );

  final int all;
  final int pending;
  final int approved;
  final int rejected;

  int of(String tab) => switch (tab) {
    'pending' => pending,
    'approved' => approved,
    'rejected' => rejected,
    _ => all,
  };
}

/// What the person may do on the list page itself.
class StudentListCan {
  const StudentListCan({
    this.create = false,
    this.import = false,
    this.verifyOtp = false,
  });

  factory StudentListCan.fromJson(Map<String, dynamic> j) => StudentListCan(
    create: asBool(j['create']),
    import: asBool(j['import']),
    verifyOtp: asBool(j['verify_otp']),
  );

  final bool create;
  final bool import;
  final bool verifyOtp;
}

/// One row of the list.
class StudentRow {
  const StudentRow({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.track = '',
    this.campus = '',
    this.source = '',
    this.approval = 'pending',
    this.approvalLabel = 'Pending',
    this.active = true,
    this.otpVerified = false,
  });

  factory StudentRow.fromJson(Map<String, dynamic> j) => StudentRow(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? '—',
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    track: asStr(j['track']) ?? '',
    campus: asStr(j['campus']) ?? '',
    source: asStr(j['source']) ?? '',
    approval: asStr(j['approval']) ?? 'pending',
    approvalLabel: asStr(j['approval_label']) ?? 'Pending',
    active: asBool(j['active']),
    otpVerified: asBool(j['otp_verified']),
  );

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String track;
  final String campus;
  final String source;
  final String approval;
  final String approvalLabel;
  final bool active;
  final bool otpVerified;

  String get trackLabel =>
      track.isEmpty ? '' : '${track[0].toUpperCase()}${track.substring(1)}';
}

/// Buttons the policy allows on one student.
class StudentCan {
  const StudentCan({
    this.approve = false,
    this.reject = false,
    this.update = false,
    this.delete = false,
    this.password = false,
    this.verifyOtp = false,
  });

  factory StudentCan.fromJson(Map<String, dynamic> j) => StudentCan(
    approve: asBool(j['approve']),
    reject: asBool(j['reject']),
    update: asBool(j['update']),
    delete: asBool(j['delete']),
    password: asBool(j['password']),
    verifyOtp: asBool(j['verify_otp']),
  );

  final bool approve;
  final bool reject;
  final bool update;
  final bool delete;
  final bool password;
  final bool verifyOtp;

  bool get any => approve || reject || password || verifyOtp;
  bool get menu => update || delete;
}

class DetailSection {
  const DetailSection(this.title, this.rows);
  final String title;
  final List<(String, String)> rows;
}

/// The website's student profile page.
class StudentDetail {
  const StudentDetail({
    required this.id,
    required this.name,
    this.campus = '',
    this.avatarUrl,
    this.email,
    this.phone,
    this.badges = const [],
    this.approval = 'pending',
    this.otpVerified = false,
    this.sections = const [],
    this.can = const StudentCan(),
  });

  factory StudentDetail.fromJson(Map<String, dynamic> j) => StudentDetail(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? '—',
    campus: asStr(j['campus']) ?? '',
    avatarUrl: asStr(j['avatar_url']),
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    badges: [for (final b in (j['badges'] as List? ?? const [])) '$b'],
    approval: asStr(j['approval']) ?? 'pending',
    otpVerified: asBool(j['otp_verified']),
    sections: [
      for (final s in asMapList(j['sections']))
        DetailSection(asStr(s['title']) ?? '', [
          for (final r in (s['rows'] as List? ?? const []))
            if (r is List && r.length >= 2) ('${r[0]}', '${r[1]}'),
        ]),
    ],
    can: StudentCan.fromJson(asMap(j['can'])),
  );

  final int id;
  final String name;
  final String campus;
  final String? avatarUrl;
  final String? email;
  final String? phone;
  final List<String> badges;
  final String approval;
  final bool otpVerified;
  final List<DetailSection> sections;
  final StudentCan can;
}

/// The list's filters. A new filter means a new list (`Paged.reset`).
class StudentFilters {
  const StudentFilters({
    this.tab = 'all',
    this.track,
    this.otp,
    this.search = '',
  });
  final String tab;
  final String? track;
  final String? otp;
  final String search;

  StudentFilters copy({
    String? tab,
    Object? track = _keep,
    Object? otp = _keep,
    String? search,
  }) => StudentFilters(
    tab: tab ?? this.tab,
    track: identical(track, _keep) ? this.track : track as String?,
    otp: identical(otp, _keep) ? this.otp : otp as String?,
    search: search ?? this.search,
  );

  static const _keep = Object();

  Map<String, dynamic> get query => {
    'approval_tab': tab,
    'student_track': ?track,
    'otp_filter': ?otp,
    if (search.trim().isNotEmpty) 'search': search.trim(),
  };
}

/// A school or college the person may put students in.
class CampusOption {
  const CampusOption({
    required this.id,
    required this.name,
    this.universityId,
    this.universityName,
  });

  factory CampusOption.fromJson(Map<String, dynamic> j) => CampusOption(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? '',
    universityId: asInt(j['university_id']),
    universityName: asStr(j['university_name']),
  );

  final int id;
  final String name;

  /// Colleges only.
  final int? universityId;
  final String? universityName;
}

/// `GET /console/students/form`: what the add, edit and import pages may use.
class StudentFormOptions {
  const StudentFormOptions({
    this.scope = 'any',
    this.schools = const [],
    this.colleges = const [],
    this.canCreate = false,
    this.canImport = false,
    this.sampleUrl,
  });

  factory StudentFormOptions.fromJson(Map<String, dynamic> j) {
    final can = asMap(j['can']);
    return StudentFormOptions(
      scope: asStr(j['scope']) ?? 'any',
      schools: [
        for (final c in asMapList(j['schools'])) CampusOption.fromJson(c),
      ],
      colleges: [
        for (final c in asMapList(j['colleges'])) CampusOption.fromJson(c),
      ],
      canCreate: asBool(can['create']),
      canImport: asBool(can['import']),
      sampleUrl: asStr(j['sample_url']),
    );
  }

  /// school | college | any
  final String scope;
  final List<CampusOption> schools;
  final List<CampusOption> colleges;
  final bool canCreate;
  final bool canImport;
  final String? sampleUrl;
}

/// The website's edit window for one student, field for field.
class StudentFormData {
  const StudentFormData([this._j = const {}]);
  final Map<String, dynamic> _j;

  String text(String field) => asStr(_j[field]) ?? '';
  int? number(String field) => asInt(_j[field]);

  /// A chosen list value: `<key>_id` with its `<key>_name`.
  (int, String)? choice(String key) {
    final id = asInt(_j['${key}_id']);
    if (id == null) return null;
    return (id, asStr(_j['${key}_name']) ?? 'Selected');
  }
}

/// What the website says after reading a CSV.
class ImportResult {
  const ImportResult({
    required this.message,
    this.added = 0,
    this.updated = 0,
    this.skipped = 0,
    this.skips = const [],
  });

  factory ImportResult.fromJson(Map<String, dynamic> j, String message) =>
      ImportResult(
        message: message,
        added: asInt(j['added']) ?? 0,
        updated: asInt(j['updated']) ?? 0,
        skipped: asInt(j['skipped']) ?? 0,
        skips: [for (final s in (j['skips'] as List? ?? const [])) '$s'],
      );

  final String message;
  final int added;
  final int updated;
  final int skipped;

  /// Why each skipped line was left out (the server sends the first 25).
  final List<String> skips;
}

class StudentsRepository {
  StudentsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<StudentRow>> list(StudentFilters f, int page) async {
    final r = await _api.get(
      '/console/students',
      query: {...f.query, 'page': page, 'per_page': 20},
    );
    return PageResult(
      [for (final j in asMapList(r.data['students'])) StudentRow.fromJson(j)],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': StudentCounts.fromJson(asMap(r.data['counts'])),
        'can': StudentListCan.fromJson(asMap(r.data['can'])),
      },
    );
  }

  Future<StudentDetail> detail(int id) async =>
      StudentDetail.fromJson((await _api.get('/console/students/$id')).data);

  /// Returns the updated student and the server's message.
  Future<(StudentDetail, String)> approve(int id, String reason) async {
    final r = await _api.post(
      '/console/students/$id/approve',
      body: {'reason': reason},
    );
    return (StudentDetail.fromJson(r.data), r.message);
  }

  Future<(StudentDetail, String)> reject(int id, String reason) async {
    final r = await _api.post(
      '/console/students/$id/reject',
      body: {'reason': reason},
    );
    return (StudentDetail.fromJson(r.data), r.message);
  }

  Future<String> setPassword(int id, String password) async => (await _api.post(
    '/console/students/$id/password',
    body: {'password': password, 'password_confirmation': password},
  )).message;

  Future<String> verifyOtp(List<int> ids) async => (await _api.post(
    '/console/students/verify-otp',
    body: {'ids': ids},
  )).message;

  Future<StudentFormOptions> formOptions() async => StudentFormOptions.fromJson(
    (await _api.get('/console/students/form')).data,
  );

  Future<StudentFormData> formData(int id) async =>
      StudentFormData((await _api.get('/console/students/$id/form')).data);

  /// Adds when [id] is null. Returns the server's message.
  Future<String> save(int? id, Map<String, dynamic> body) async =>
      (id == null
              ? await _api.post('/console/students', body: body)
              : await _api.put('/console/students/$id', body: body))
          .message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/students/$id')).message;

  Future<ImportResult> import(String path, String name) async {
    final r = await _api.upload(
      '/console/students/import',
      field: 'csv_file',
      filePath: path,
      fileName: name,
    );
    return ImportResult.fromJson(r.data, r.message);
  }
}

final studentsRepoProvider = Provider<StudentsRepository>(
  (ref) => StudentsRepository(ref.watch(apiProvider)),
);

/// The first page of students waiting for approval, with the counts of every
/// tab: what the dashboard shows a person who may see students.
final studentSummaryProvider =
    FutureProvider.autoDispose<PageResult<StudentRow>>(
      (ref) => ref
          .watch(studentsRepoProvider)
          .list(const StudentFilters(tab: 'pending'), 1),
      retry: (_, _) => null,
    );

final studentFormOptionsProvider =
    FutureProvider.autoDispose<StudentFormOptions>(
      (ref) => ref.watch(studentsRepoProvider).formOptions(),
      retry: (_, _) => null,
    );

/// The saved values behind the edit page.
final studentFormDataProvider = FutureProvider.autoDispose
    .family<StudentFormData, int>(
      (ref, id) => ref.watch(studentsRepoProvider).formData(id),
      retry: (_, _) => null,
    );

final studentDetailProvider = FutureProvider.autoDispose
    .family<StudentDetail, int>(
      (ref, id) => ref.watch(studentsRepoProvider).detail(id),
      retry: (_, _) => null,
    );
