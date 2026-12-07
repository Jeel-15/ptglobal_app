import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// `school` or `college`: the website has one page for each; the app has one
/// screen for both.
typedef CampusKind = String;

class CampusCounts {
  const CampusCounts({
    this.all = 0,
    this.pending = 0,
    this.approved = 0,
    this.rejected = 0,
  });

  factory CampusCounts.fromJson(Map<String, dynamic> j) => CampusCounts(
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

/// What this login may do on one campus: only Edit lives in the app (adding,
/// approving, merging, deleting and owner access are Super Admin work, done on
/// the website).
class CampusCan {
  const CampusCan({this.edit = false});

  factory CampusCan.fromJson(Map<String, dynamic> j) =>
      CampusCan(edit: asBool(j['edit']));

  final bool edit;
}

class CampusRow {
  const CampusRow({
    required this.id,
    required this.kind,
    required this.name,
    this.code,
    this.city,
    this.state,
    this.source = '',
    this.approval = 0,
    this.active = true,
  });

  factory CampusRow.fromJson(Map<String, dynamic> j) => CampusRow(
    id: asInt(j['id']) ?? 0,
    kind: asStr(j['kind']) ?? 'school',
    name: asStr(j['name']) ?? '—',
    code: asStr(j['code']),
    city: asStr(j['city']),
    state: asStr(j['state']),
    source: asStr(j['source']) ?? '',
    approval: asInt(j['approval']) ?? 0,
    active: asBool(j['active']),
  );

  final int id;
  final CampusKind kind;
  final String name;
  final String? code;
  final String? city;
  final String? state;
  final String source;

  /// 0 pending, 1 approved, 2 rejected (the website's numbers).
  final int approval;
  final bool active;

  String get approvalLabel => switch (approval) {
    1 => 'Approved',
    2 => 'Rejected',
    _ => 'Pending',
  };

  String get sourceLabel => switch (source) {
    'csv' => 'CSV',
    'website' => 'Website',
    _ => 'Manual',
  };

  String get place =>
      [city, state].whereType<String>().where((v) => v.isNotEmpty).join(', ');
}

class CampusDetail {
  const CampusDetail({
    required this.row,
    this.address,
    this.pincode,
    this.email,
    this.phone,
    this.website,
    this.remarks,
    this.approvedAt,
    this.createdAt,
    this.owner,
    this.boards = const [],
    this.university,
    this.members = 0,
    this.students = 0,
    this.can = const CampusCan(),
  });

  factory CampusDetail.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['campus']);
    final o = asMap(c['owner']);
    return CampusDetail(
      row: CampusRow.fromJson(c),
      address: asStr(c['address']),
      pincode: asStr(c['pincode']),
      email: asStr(c['email']),
      phone: asStr(c['phone']),
      website: asStr(c['website']),
      remarks: asStr(c['remarks']),
      approvedAt: asStr(c['approved_at']),
      createdAt: asStr(c['created_at']),
      owner: o.isEmpty
          ? null
          : (
              name: asStr(o['name']) ?? '—',
              email: asStr(o['email']),
              phone: asStr(o['phone']),
            ),
      boards: [
        for (final b in asMapList(c['boards']))
          [
            asStr(b['name']) ?? '',
            asStr(b['code']) ?? '',
          ].where((v) => v.isNotEmpty).join(' · '),
      ],
      university: asStr(c['university']),
      members: asInt(c['members']) ?? 0,
      students: asInt(c['students']) ?? 0,
      can: CampusCan.fromJson(asMap(j['can'])),
    );
  }

  final CampusRow row;
  final String? address;
  final String? pincode;
  final String? email;
  final String? phone;
  final String? website;
  final String? remarks;
  final String? approvedAt;
  final String? createdAt;
  final ({String name, String? email, String? phone})? owner;
  final List<String> boards;
  final String? university;
  final int members;
  final int students;
  final CampusCan can;
}

/// What the edit form starts with (the website's edit window).
class CampusFormData {
  const CampusFormData([this._j = const {}]);
  final Map<String, dynamic> _j;

  String text(String field) => asStr(_j[field]) ?? '';
  int? number(String field) => asInt(_j[field]);
  bool get hasOwner => asBool(_j['has_owner']);

  (int, String)? choice(String key) {
    final id = asInt(_j['${key}_id']);
    if (id == null) return null;
    return (id, asStr(_j['${key}_name']) ?? 'Selected');
  }
}

class CampusFilters {
  const CampusFilters({this.tab = 'all', this.search = ''});
  final String tab;
  final String search;

  CampusFilters copy({String? tab, String? search}) =>
      CampusFilters(tab: tab ?? this.tab, search: search ?? this.search);
}

class CampusesRepository {
  CampusesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<CampusRow>> list(
    CampusKind kind,
    CampusFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/campuses/$kind',
      query: {
        'tab': f.tab,
        if (f.search.trim().isNotEmpty) 'search': f.search.trim(),
        'page': page,
        'per_page': 20,
      },
    );
    return PageResult(
      [for (final j in asMapList(r.data['campuses'])) CampusRow.fromJson(j)],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {'counts': CampusCounts.fromJson(asMap(r.data['counts']))},
    );
  }

  Future<CampusDetail> detail(CampusKind kind, int id) async =>
      CampusDetail.fromJson(
        (await _api.get('/console/campuses/$kind/$id')).data,
      );

  Future<CampusFormData> formData(CampusKind kind, int id) async =>
      CampusFormData((await _api.get('/console/campuses/$kind/$id/form')).data);

  Future<String> save(
    CampusKind kind,
    int id,
    Map<String, dynamic> body,
  ) async =>
      (await _api.put('/console/campuses/$kind/$id', body: body)).message;
}

final campusesRepoProvider = Provider<CampusesRepository>(
  (ref) => CampusesRepository(ref.watch(apiProvider)),
);

final campusFormProvider = FutureProvider.autoDispose
    .family<CampusFormData, (CampusKind, int)>(
      (ref, key) => ref.watch(campusesRepoProvider).formData(key.$1, key.$2),
      retry: (_, _) => null,
    );

final campusDetailProvider = FutureProvider.autoDispose
    .family<CampusDetail, (CampusKind, int)>(
      (ref, key) => ref.watch(campusesRepoProvider).detail(key.$1, key.$2),
      retry: (_, _) => null,
    );
