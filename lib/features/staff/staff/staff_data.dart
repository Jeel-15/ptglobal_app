import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/util/class_label.dart';
import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../students/students_data.dart' show DetailSection;

/// One school or college the person may look at on the Staff page.
class ConsoleCampus {
  const ConsoleCampus({
    required this.type,
    required this.id,
    required this.name,
  });

  /// school | college
  final String type;
  final int id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is ConsoleCampus && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);
}

/// The Staff page's own buttons (staff.add / edit / delete / assign).
class StaffCan {
  const StaffCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.assign = false,
  });

  factory StaffCan.fromJson(Map<String, dynamic> j) => StaffCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
    assign: asBool(j['assign']),
  );

  final bool add;
  final bool edit;
  final bool delete;
  final bool assign;
}

class StaffRow {
  const StaffRow({
    required this.id,
    required this.type,
    required this.name,
    this.email,
    this.phone,
    this.avatarUrl,
    this.role = '',
    this.designation,
    this.teaching = '',
    this.campus = '',
    this.active = true,
    this.isOwner = false,
    this.can = const StaffCan(),
  });

  factory StaffRow.fromJson(Map<String, dynamic> j) => StaffRow(
    id: asInt(j['id']) ?? 0,
    type: asStr(j['type']) ?? 'school',
    name: asStr(j['name']) ?? '—',
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    avatarUrl: asStr(j['avatar_url']),
    role: asStr(j['role']) ?? '',
    designation: asStr(j['designation']),
    // Classes are named by number on the website; semesters are left alone.
    teaching: (asStr(j['type']) ?? 'school') == 'college'
        ? (asStr(j['teaching']) ?? '')
        : classLabels(asStr(j['teaching']) ?? ''),
    campus: asStr(j['campus']) ?? '',
    active: asBool(j['active']),
    isOwner: asBool(j['is_owner']),
    can: StaffCan.fromJson(asMap(j['can'])),
  );

  final int id;
  final String type;
  final String name;
  final String? email;
  final String? phone;
  final String? avatarUrl;
  final String role;
  final String? designation;
  final String teaching;
  final String campus;
  final bool active;
  final bool isOwner;
  final StaffCan can;
}

class StaffDetail {
  const StaffDetail({
    required this.id,
    required this.type,
    required this.name,
    this.campus = '',
    this.avatarUrl,
    this.email,
    this.phone,
    this.badges = const [],
    this.sections = const [],
    this.can = const StaffCan(),
  });

  factory StaffDetail.fromJson(Map<String, dynamic> j) => StaffDetail(
    id: asInt(j['id']) ?? 0,
    type: asStr(j['type']) ?? 'school',
    name: asStr(j['name']) ?? '—',
    campus: asStr(j['campus']) ?? '',
    avatarUrl: asStr(j['avatar_url']),
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    badges: [for (final b in (j['badges'] as List? ?? const [])) '$b'],
    sections: [
      for (final s in asMapList(j['sections']))
        DetailSection(asStr(s['title']) ?? '', [
          for (final r in (s['rows'] as List? ?? const []))
            if (r is List && r.length >= 2) ('${r[0]}', '${r[1]}'),
        ]),
    ],
    can: StaffCan.fromJson(asMap(j['can'])),
  );

  final int id;
  final String type;
  final String name;
  final String campus;
  final String? avatarUrl;
  final String? email;
  final String? phone;
  final List<String> badges;
  final List<DetailSection> sections;
  final StaffCan can;
}

/// A role the person may give on a campus. [teaching] says whether the role
/// also asks for classes (school) or semesters (college).
class RoleOption {
  const RoleOption({
    required this.id,
    required this.name,
    this.teaching,
    this.teachingRequired = false,
  });

  factory RoleOption.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['teaching']);
    return RoleOption(
      id: asInt(j['id']) ?? 0,
      name: asStr(j['name']) ?? '',
      teaching: asStr(t['kind']),
      teachingRequired: asBool(t['required']),
    );
  }

  final int id;
  final String name;
  final String? teaching;
  final bool teachingRequired;
}

/// One extra field a role asks for (the website's Roles page defines them).
class RoleField {
  const RoleField({
    required this.key,
    required this.label,
    this.type = 'text',
    this.required = false,
    this.placeholder,
    this.options = const [],
  });

  factory RoleField.fromJson(Map<String, dynamic> j) => RoleField(
    key: asStr(j['field_key']) ?? '',
    label: asStr(j['label']) ?? '',
    type: asStr(j['field_type']) ?? 'text',
    required: asBool(j['is_required']),
    placeholder: asStr(j['placeholder']),
    options: [
      for (final o in (j['options'] as List? ?? const []))
        if (o is Map) '${o['label'] ?? o['value'] ?? ''}' else '$o',
    ],
  );

  final String key;
  final String label;
  final String type;
  final bool required;
  final String? placeholder;
  final List<String> options;
}

/// What a role's form needs: its fields and the teaching block.
class RoleSchema {
  const RoleSchema({
    this.fields = const [],
    this.teaching,
    this.teachingRequired = false,
  });

  factory RoleSchema.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['teaching']);
    return RoleSchema(
      fields: [for (final f in asMapList(j['fields'])) RoleField.fromJson(f)],
      teaching: asStr(t['kind']),
      teachingRequired: asBool(t['required']),
    );
  }

  final List<RoleField> fields;
  final String? teaching;
  final bool teachingRequired;
}

/// A chosen list value.
typedef Pick = ({int id, String text});

Pick? _pick(Object? v) {
  final m = asMap(v);
  final id = asInt(m['id']);
  return id == null ? null : (id: id, text: asStr(m['text']) ?? '');
}

/// The saved values the edit form starts with.
class StaffFormData {
  const StaffFormData({
    required this.roleId,
    this.name = '',
    this.email = '',
    this.phone = '',
    this.active = true,
    this.isOwner = false,
    this.campus = '',
    this.campusId = 0,
    this.values = const {},
    this.schema = const RoleSchema(),
    this.board,
    this.medium,
    this.grades = const [],
    this.degreeLevel,
    this.degree,
    this.major,
    this.semesters = const [],
  });

  factory StaffFormData.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['teaching_scope']);
    return StaffFormData(
      roleId: asInt(j['role_id']) ?? 0,
      name: asStr(j['name']) ?? '',
      email: asStr(j['email']) ?? '',
      phone: asStr(j['phone']) ?? '',
      active: asInt(j['status']) != 0,
      isOwner: asBool(j['is_owner']),
      campus: asStr(j['campus']) ?? '',
      campusId: asInt(j['campus_id']) ?? 0,
      values: asMap(j['field_values']),
      schema: RoleSchema.fromJson(j),
      board: _pick(t['board']),
      medium: _pick(t['medium']),
      grades: [
        for (final g in asMapList(t['grades']))
          (id: asInt(g['id']) ?? 0, text: classLabel(asStr(g['text']) ?? '')),
      ],
      degreeLevel: _pick(t['degree_level']),
      degree: _pick(t['degree']),
      major: _pick(t['major']),
      semesters: [
        for (final g in asMapList(t['semesters']))
          (id: asInt(g['id']) ?? 0, text: asStr(g['text']) ?? ''),
      ],
    );
  }

  final int roleId;
  final String name;
  final String email;
  final String phone;
  final bool active;
  final bool isOwner;
  final String campus;
  final int campusId;
  final Map<String, dynamic> values;
  final RoleSchema schema;
  final Pick? board;
  final Pick? medium;
  final List<Pick> grades;
  final Pick? degreeLevel;
  final Pick? degree;
  final Pick? major;
  final List<Pick> semesters;
}

/// One switch of the permissions window.
class PermItem {
  const PermItem(this.name, this.label);
  final String name;
  final String label;
}

class PermModule {
  const PermModule({
    required this.key,
    required this.label,
    required this.group,
    required this.items,
  });
  final String key;
  final String label;
  final String group;
  final List<PermItem> items;
}

/// The website's Permissions window for one person: what their role gives
/// ([template]), what was changed for them ([overrides]: allow / deny), what
/// they have now ([effective]) and the switches this actor may flip.
class StaffPermissions {
  const StaffPermissions({
    required this.userName,
    this.roles = const [],
    this.template = const {},
    this.overrides = const {},
    this.effective = const {},
    this.modules = const [],
  });

  factory StaffPermissions.fromJson(Map<String, dynamic> j) {
    List<String> names(Object? v) => [
      for (final x in (v as List? ?? const [])) '$x',
    ];
    return StaffPermissions(
      userName: asStr(j['user_name']) ?? '',
      roles: names(j['roles']),
      template: names(j['template']).toSet(),
      overrides: {
        for (final e in asMap(j['overrides']).entries) e.key: '${e.value}',
      },
      effective: names(j['effective']).toSet(),
      modules: [
        for (final m in asMapList(j['modules']))
          PermModule(
            key: asStr(m['key']) ?? '',
            label: asStr(m['label']) ?? '',
            group: asStr(m['group']) ?? '',
            items: [
              for (final p in asMapList(m['permissions']))
                PermItem(asStr(p['name']) ?? '', asStr(p['label']) ?? ''),
            ],
          ),
      ],
    );
  }

  final String userName;
  final List<String> roles;
  final Set<String> template;
  final Map<String, String> overrides;
  final Set<String> effective;
  final List<PermModule> modules;
}

/// Which member: the website keeps school and college members apart.
typedef StaffKey = ({String type, int id});

class StaffAdminRepository {
  StaffAdminRepository(this._api);
  final ApiClient _api;

  /// With no [campus] the server lists nobody (like the website) but still
  /// answers with the campuses to choose from and the page's buttons.
  Future<PageResult<StaffRow>> list(
    ConsoleCampus? campus,
    String search,
    int page,
  ) async {
    final r = await _api.get(
      '/console/staff',
      query: {
        if (campus != null) ...{
          'scope': campus.type,
          if (campus.type == 'college')
            'college_id': campus.id
          else
            'school_id': campus.id,
        },
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'per_page': 20,
      },
    );
    final campuses = asMap(r.data['campuses']);
    return PageResult(
      [for (final j in asMapList(r.data['staff'])) StaffRow.fromJson(j)],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'can': StaffCan.fromJson(asMap(r.data['can'])),
        'total': asInt((r.meta ?? const {})['total']) ?? 0,
        'campuses': [
          for (final c in asMapList(campuses['schools']))
            ConsoleCampus(
              type: 'school',
              id: asInt(c['id']) ?? 0,
              name: asStr(c['name']) ?? '',
            ),
          for (final c in asMapList(campuses['colleges']))
            ConsoleCampus(
              type: 'college',
              id: asInt(c['id']) ?? 0,
              name: asStr(c['name']) ?? '',
            ),
        ],
      },
    );
  }

  Future<StaffDetail> detail(StaffKey k) async => StaffDetail.fromJson(
    (await _api.get('/console/staff/${k.type}/${k.id}')).data,
  );

  Future<List<RoleOption>> roles(ConsoleCampus c) async {
    final r = await _api.get(
      '/console/staff/roles',
      query: {
        'scope': c.type,
        if (c.type == 'college') 'college_id': c.id else 'school_id': c.id,
      },
    );
    return [for (final j in asMapList(r.data['items'])) RoleOption.fromJson(j)];
  }

  Future<RoleSchema> schema(int roleId, String scope) async =>
      RoleSchema.fromJson(
        (await _api.get(
          '/console/staff/form-schema',
          query: {'role_id': roleId, 'scope': scope},
        )).data,
      );

  Future<StaffFormData> formData(StaffKey k) async => StaffFormData.fromJson(
    (await _api.get('/console/staff/${k.type}/${k.id}/form')).data,
  );

  /// Adds when [key] is null (the body names the campus). Server's message back.
  Future<String> save(StaffKey? key, Map<String, dynamic> body) async =>
      (key == null
              ? await _api.post('/console/staff', body: body)
              : await _api.put(
                  '/console/staff/${key.type}/${key.id}',
                  body: body,
                ))
          .message;

  static String _permPath(StaffKey k) =>
      '/console/staff/${k.type}/${k.id}/permissions';

  Future<StaffPermissions> permissions(StaffKey k) async =>
      StaffPermissions.fromJson((await _api.get(_permPath(k))).data);

  Future<String> savePermissions(StaffKey k, List<String> names) async =>
      (await _api.put(_permPath(k), body: {'permissions': names})).message;

  Future<String> delete(StaffKey k) async =>
      (await _api.delete('/console/staff/${k.type}/${k.id}')).message;
}

final staffRepoProvider = Provider<StaffAdminRepository>(
  (ref) => StaffAdminRepository(ref.watch(apiProvider)),
);

final staffDetailProvider = FutureProvider.autoDispose
    .family<StaffDetail, StaffKey>(
      (ref, k) => ref.watch(staffRepoProvider).detail(k),
      retry: (_, _) => null,
    );

final staffRolesProvider = FutureProvider.autoDispose
    .family<List<RoleOption>, ConsoleCampus>(
      (ref, c) => ref.watch(staffRepoProvider).roles(c),
      retry: (_, _) => null,
    );

final staffFormDataProvider = FutureProvider.autoDispose
    .family<StaffFormData, StaffKey>(
      (ref, k) => ref.watch(staffRepoProvider).formData(k),
      retry: (_, _) => null,
    );

final staffPermissionsProvider = FutureProvider.autoDispose
    .family<StaffPermissions, StaffKey>(
      (ref, k) => ref.watch(staffRepoProvider).permissions(k),
      retry: (_, _) => null,
    );
