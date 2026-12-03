import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/session/auth_models.dart';
import '../../core/util/json.dart';

/// A school or college the staff member works at.
class StaffCampus {
  const StaffCampus({
    required this.type,
    required this.name,
    this.role,
    this.designation,
    this.department,
  });

  factory StaffCampus.fromJson(Map<String, dynamic> j) => StaffCampus(
    type: asStr(j['type']) ?? 'school',
    name: asStr(j['name']) ?? '',
    role: asStr(j['role']),
    designation: asStr(j['designation']),
    department: asStr(j['department']),
  );

  final String type;
  final String name;
  final String? role;
  final String? designation;
  final String? department;

  bool get isCollege => type == 'college';

  /// "Mathematics · Teacher", whichever exist.
  String get line => [
    department,
    designation ?? role,
  ].whereType<String>().where((v) => v.trim().isNotEmpty).join(' · ');
}

/// `GET /staff/profile`: the app's My Profile for teachers, principals, HODs,
/// professors and campus admins.
class StaffProfile {
  const StaffProfile({
    required this.user,
    this.roleLabel = 'Staff',
    this.statusLabel = '',
    this.memberSince,
    this.lastLogin,
    this.emailVerified = false,
    this.campuses = const [],
    this.scopeLabels = const [],
  });

  factory StaffProfile.fromJson(Map<String, dynamic> j) {
    final scope = asMap(j['teaching_scope']);
    return StaffProfile(
      user: AuthUser.fromJson(asMap(j['user'])),
      roleLabel: asStr(j['role_label']) ?? 'Staff',
      statusLabel: asStr(j['status_label']) ?? '',
      memberSince: asStr(j['member_since']),
      lastLogin: asStr(j['last_login']),
      emailVerified: asBool(j['email_verified']),
      campuses: [
        for (final c in asMapList(j['campuses'])) StaffCampus.fromJson(c),
      ],
      scopeLabels: [
        for (final key in const ['grade_labels', 'semester_labels'])
          if (scope[key] is List)
            for (final v in scope[key] as List)
              if (asStr(v) != null)
                // The server sends a bare "6" for a class: say "Class 6".
                RegExp(r'^\d+$').hasMatch(asStr(v)!)
                    ? 'Class ${asStr(v)}'
                    : asStr(v)!,
      ],
    );
  }

  final AuthUser user;
  final String roleLabel;
  final String statusLabel;
  final String? memberSince;
  final String? lastLogin;
  final bool emailVerified;
  final List<StaffCampus> campuses;

  /// Classes (school) or semesters (college) this person teaches.
  final List<String> scopeLabels;

  /// "Demo School" or "Demo School · Demo College".
  String get campusLine => campuses.map((c) => c.name).join(' · ');
}

/// One KPI card of the dashboard.
class StatCard {
  const StatCard({
    required this.label,
    required this.value,
    this.tone = 'navy',
    this.change = '',
    this.changeLabel = '',
    this.down = false,
  });

  factory StatCard.fromJson(Map<String, dynamic> j) => StatCard(
    label: asStr(j['label']) ?? '',
    value: asInt(j['value']) ?? 0,
    tone: asStr(j['tone']) ?? 'navy',
    change: asStr(j['change']) ?? '',
    changeLabel: asStr(j['change_label']) ?? '',
    down: asBool(j['down']),
  );

  final String label;
  final int value;
  final String tone;
  final String change;
  final String changeLabel;
  final bool down;
}

/// "Registrations today": a small table, one list item per row.
class DashList {
  const DashList({
    required this.key,
    required this.label,
    this.heads = const [],
    this.rows = const [],
    this.total = 0,
    this.alert = false,
    this.empty = '',
  });

  factory DashList.fromJson(Map<String, dynamic> j) => DashList(
    key: asStr(j['key']) ?? '',
    label: asStr(j['label']) ?? '',
    heads: [for (final h in (j['heads'] as List? ?? const [])) '$h'],
    rows: [
      for (final r in (j['rows'] as List? ?? const []))
        if (r is List) [for (final c in r) '$c'],
    ],
    total: asInt(j['total']) ?? 0,
    alert: asBool(j['alert']),
    empty: asStr(j['empty']) ?? '',
  );

  final String key;
  final String label;
  final List<String> heads;
  final List<List<String>> rows;
  final int total;
  final bool alert;
  final String empty;
}

/// `GET /staff/dashboard`: what the website's admin dashboard shows this role.
class StaffDashboard {
  const StaffDashboard({
    this.scopeTitle = '',
    this.scopeNote = '',
    this.dateLabel = '',
    this.cards = const [],
    this.lists = const [],
  });

  factory StaffDashboard.fromJson(Map<String, dynamic> j) => StaffDashboard(
    scopeTitle: asStr(j['scope_title']) ?? '',
    scopeNote: asStr(j['scope_note']) ?? '',
    dateLabel: asStr(j['date_label']) ?? '',
    cards: [for (final c in asMapList(j['cards'])) StatCard.fromJson(c)],
    lists: [for (final l in asMapList(j['lists'])) DashList.fromJson(l)],
  );

  final String scopeTitle;
  final String scopeNote;
  final String dateLabel;
  final List<StatCard> cards;
  final List<DashList> lists;
}

class StaffRepository {
  StaffRepository(this._api);
  final ApiClient _api;

  Future<StaffProfile> profile() async =>
      StaffProfile.fromJson((await _api.get('/staff/profile')).data);

  Future<StaffDashboard> dashboard() async =>
      StaffDashboard.fromJson((await _api.get('/staff/dashboard')).data);

  Future<StaffProfile> update({required String name, String? phone}) async =>
      StaffProfile.fromJson(
        (await _api.put(
          '/staff/profile',
          body: {'name': name, 'phone': phone},
        )).data,
      );
}

final staffRepoProvider = Provider<StaffRepository>(
  (ref) => StaffRepository(ref.watch(apiProvider)),
);

final staffProfileProvider = FutureProvider.autoDispose<StaffProfile>(
  (ref) => ref.watch(staffRepoProvider).profile(),
  retry: (_, _) => null,
);

/// Only asked for when the role has `dashboard.view`, as on the website.
final staffDashboardProvider = FutureProvider.autoDispose<StaffDashboard>(
  (ref) => ref.watch(staffRepoProvider).dashboard(),
  retry: (_, _) => null,
);
