import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util/class_label.dart';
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

/// The classes (school) or semesters (college) a teacher / professor teaches, and
/// whether this role may change them (the website's "Teaching scope" tab).
class TeachingScope {
  const TeachingScope({
    this.canEdit = false,
    this.college = false,
    this.required = false,
    this.boardId,
    this.degreeId,
    this.mediumId,
    this.mediumName,
    this.majorId,
    this.majorName,
    this.picked = const [],
  });

  factory TeachingScope.fromJson(Map<String, dynamic> j) {
    final college = asStr(j['kind']) == 'college';
    final ids = j[college ? 'semester_ids' : 'grade_ids'];
    final labels = j[college ? 'semester_labels' : 'grade_labels'];
    return TeachingScope(
      canEdit: asBool(j['can_edit']),
      college: college,
      required: asBool(j[college ? 'semesters_required' : 'grades_required']),
      boardId: asInt(j['board_id']),
      degreeId: asInt(j['degree_id']),
      mediumId: asInt(j['medium_id']),
      mediumName: asStr(j['medium_name']),
      majorId: asInt(j['major_id']),
      majorName: asStr(j['major_name']),
      picked: [
        if (ids is List)
          for (var i = 0; i < ids.length; i++)
            (
              id: asInt(ids[i]) ?? 0,
              text: labels is List && i < labels.length
                  ? _label('${labels[i]}')
                  : '#${ids[i]}',
            ),
      ],
    );
  }

  /// The server sends a bare "6" for a class: say "Class 6".
  static String _label(String v) => classLabel(v);

  final bool canEdit;
  final bool college;
  final bool required;

  /// The lists are those of the person's own board / degree.
  final int? boardId;
  final int? degreeId;
  final int? mediumId;
  final String? mediumName;
  final int? majorId;
  final String? majorName;

  /// The classes or semesters saved now.
  final List<({int id, String text})> picked;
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
    this.teaching,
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
      teaching: scope.isEmpty ? null : TeachingScope.fromJson(scope),
      scopeLabels: [
        for (final key in const ['grade_labels', 'semester_labels'])
          if (scope[key] is List)
            for (final v in scope[key] as List)
              if (asStr(v) != null)
                // The server sends a bare "6" for a class: say "Class 6".
                classLabel(asStr(v)!),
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

  /// Null when the person has no school or college.
  final TeachingScope? teaching;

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
/// One of the dashboard's "Insights" charts, as numbers.
class Insight {
  const Insight({
    required this.key,
    this.title = '',
    this.subtitle = '',
    this.labels = const [],
    this.values = const [],
    this.label = '',
  });

  factory Insight.fromJson(String key, Map<String, dynamic> j) => Insight(
    key: key,
    title: asStr(j['title']) ?? '',
    subtitle: asStr(j['subtitle']) ?? '',
    labels: [for (final l in (j['labels'] as List? ?? const [])) '$l'],
    values: [for (final v in (j['values'] as List? ?? const [])) asInt(v) ?? 0],
    label: asStr(j['label']) ?? '',
  );

  /// pipeline, radial, donut or bars.
  final String key;
  final String title;
  final String subtitle;
  final List<String> labels;
  final List<int> values;
  final String label;
}

class StaffDashboard {
  const StaffDashboard({
    this.scopeTitle = '',
    this.scopeNote = '',
    this.dateLabel = '',
    this.cards = const [],
    this.lists = const [],
    this.insights = const [],
  });

  factory StaffDashboard.fromJson(Map<String, dynamic> j) => StaffDashboard(
    scopeTitle: asStr(j['scope_title']) ?? '',
    scopeNote: asStr(j['scope_note']) ?? '',
    dateLabel: asStr(j['date_label']) ?? '',
    cards: [for (final c in asMapList(j['cards'])) StatCard.fromJson(c)],
    lists: [for (final l in asMapList(j['lists'])) DashList.fromJson(l)],
    insights: [
      for (final k in const ['pipeline', 'radial', 'donut', 'bars'])
        if (j['insights'] is Map && (j['insights'] as Map)[k] is Map)
          Insight.fromJson(k, asMap((j['insights'] as Map)[k])),
    ],
  );

  final String scopeTitle;
  final String scopeNote;

  /// The note only says the campus name the title already shows.
  bool get repeatsTitle {
    final note = scopeNote.replaceFirst(RegExp(r'\.\s*$'), '').trim();
    final title = scopeTitle.trim();
    return note.isNotEmpty && (title == note || title.endsWith(' $note'));
  }

  final String dateLabel;
  final List<StatCard> cards;
  final List<DashList> lists;
  final List<Insight> insights;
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

  /// Medium + classes (school) or major + semesters (college), saved by the
  /// website's own code: a Teacher needs a class, a Professor a semester.
  Future<StaffProfile> saveTeaching({
    int? mediumId,
    int? majorId,
    required List<int> ids,
    required bool college,
  }) async => StaffProfile.fromJson(
    (await _api.put(
      '/staff/profile/teaching-scope',
      body: college
          ? {'major_id': majorId, 'semester_ids': ids}
          : {'medium_id': mediumId, 'grade_ids': ids},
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
