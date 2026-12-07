import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../staff/staff_data.dart' show ConsoleCampus, PermItem, PermModule;

/// The buttons the website shows on one role row.
class RoleCan {
  const RoleCan({this.edit = false, this.assign = false, this.delete = false});

  factory RoleCan.fromJson(Map<String, dynamic> j) => RoleCan(
    edit: asBool(j['edit']),
    assign: asBool(j['assign']),
    delete: asBool(j['delete']),
  );

  final bool edit;
  final bool assign;
  final bool delete;
}

/// One campus role: a line of the list, and (with the extra ids) its profile.
class CampusRole {
  const CampusRole({
    required this.id,
    required this.name,
    this.description = '',
    this.scope = 'school',
    this.campus = '',
    this.parent,
    this.isSystem = false,
    this.active = true,
    this.permissionsCount = 0,
    this.can = const RoleCan(),
    this.schoolId,
    this.collegeId,
    this.parentId,
    this.fieldsCount = 0,
  });

  factory CampusRole.fromJson(Map<String, dynamic> j) => CampusRole(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? '—',
    description: asStr(j['description']) ?? '',
    scope: asStr(j['scope']) ?? 'school',
    campus: asStr(j['campus']) ?? '',
    parent: asStr(j['parent']),
    isSystem: asBool(j['is_system']),
    active: asBool(j['active']),
    permissionsCount: asInt(j['permissions_count']) ?? 0,
    can: RoleCan.fromJson(asMap(j['can'])),
    schoolId: asInt(j['school_id']),
    collegeId: asInt(j['college_id']),
    parentId: asInt(j['parent_id']),
    fieldsCount: asInt(j['fields_count']) ?? 0,
  );

  final int id;
  final String name;
  final String description;
  final String scope;
  final String campus;
  final String? parent;
  final bool isSystem;
  final bool active;
  final int permissionsCount;
  final RoleCan can;
  final int? schoolId;
  final int? collegeId;
  final int? parentId;
  final int fieldsCount;
}

/// A role it can sit under.
class ParentRole {
  const ParentRole(this.id, this.name);
  final int id;
  final String name;
}

class RolePermissions {
  const RolePermissions({
    required this.name,
    this.selected = const {},
    this.modules = const [],
  });

  factory RolePermissions.fromJson(Map<String, dynamic> j) => RolePermissions(
    name: asStr(j['name']) ?? '',
    selected: {for (final x in (j['selected'] as List? ?? const [])) '$x'},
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

  final String name;
  final Set<String> selected;
  final List<PermModule> modules;
}

/// One extra box the role asks for on the staff form.
class RoleFieldDef {
  RoleFieldDef({
    this.id,
    required this.key,
    required this.label,
    this.type = 'text',
    this.options = const [],
    this.placeholder = '',
    this.required = false,
    this.mapsTo,
  });

  factory RoleFieldDef.fromJson(Map<String, dynamic> j) => RoleFieldDef(
    id: asInt(j['id']),
    key: asStr(j['field_key']) ?? '',
    label: asStr(j['label']) ?? '',
    type: asStr(j['field_type']) ?? 'text',
    options: [for (final o in (j['options'] as List? ?? const [])) '$o'],
    placeholder: asStr(j['placeholder']) ?? '',
    required: asBool(j['is_required']),
    mapsTo: asStr(j['maps_to']),
  );

  static const types = {
    'text': 'Text',
    'email': 'Email',
    'number': 'Number',
    'select': 'Single choice',
    'multiselect': 'Multiple choice',
    'date': 'Date',
    'textarea': 'Long text',
  };

  int? id;
  String key;
  String label;
  String type;
  List<String> options;
  String placeholder;
  bool required;
  String? mapsTo;

  bool get hasOptions => type == 'select' || type == 'multiselect';

  Map<String, dynamic> toJson(int order) => {
    if (id != null) 'id': id,
    'field_key': key,
    'label': label,
    'field_type': type,
    'options': hasOptions ? options : null,
    'placeholder': placeholder.isEmpty ? null : placeholder,
    'is_required': required,
    'sort_order': order,
    if (mapsTo != null) 'maps_to': mapsTo,
    'status': true,
  };

  RoleFieldDef copy() => RoleFieldDef(
    id: id,
    key: key,
    label: label,
    type: type,
    options: [...options],
    placeholder: placeholder,
    required: required,
    mapsTo: mapsTo,
  );
}

class RoleFields {
  const RoleFields({
    required this.roleName,
    this.canEdit = false,
    this.fields = const [],
  });

  factory RoleFields.fromJson(Map<String, dynamic> j) => RoleFields(
    roleName: asStr(j['role_name']) ?? '',
    canEdit: asBool(j['can_edit']),
    fields: [for (final f in asMapList(j['fields'])) RoleFieldDef.fromJson(f)],
  );

  final String roleName;
  final bool canEdit;
  final List<RoleFieldDef> fields;
}

class CampusRolesRepository {
  CampusRolesRepository(this._api);
  final ApiClient _api;

  Map<String, dynamic> _campusQuery(ConsoleCampus c) => {
    'scope': c.type,
    if (c.type == 'college') 'college_id': c.id else 'school_id': c.id,
  };

  Future<PageResult<CampusRole>> list(
    ConsoleCampus? campus,
    String search,
    int page,
  ) async {
    final r = await _api.get(
      '/console/campus-roles',
      query: {
        if (campus != null) ..._campusQuery(campus),
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'per_page': 20,
      },
    );
    final campuses = asMap(r.data['campuses']);
    return PageResult(
      [for (final j in asMapList(r.data['roles'])) CampusRole.fromJson(j)],
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'canAdd': asBool(asMap(r.data['can'])['add']),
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

  Future<CampusRole> detail(int id) async =>
      CampusRole.fromJson((await _api.get('/console/campus-roles/$id')).data);

  Future<List<ParentRole>> parents(ConsoleCampus c) async {
    final r = await _api.get(
      '/console/campus-roles/parents',
      query: _campusQuery(c),
    );
    return [
      for (final j in asMapList(r.data['items']))
        ParentRole(asInt(j['id']) ?? 0, asStr(j['name']) ?? ''),
    ];
  }

  /// Adds when [id] is null (the body names the campus). Returns the role id
  /// and the server's message.
  Future<(int, String)> save(int? id, Map<String, dynamic> body) async {
    final r = id == null
        ? await _api.post('/console/campus-roles', body: body)
        : await _api.put('/console/campus-roles/$id', body: body);
    return (asInt(r.data['id']) ?? id ?? 0, r.message);
  }

  Future<String> delete(int id) async =>
      (await _api.delete('/console/campus-roles/$id')).message;

  Future<RolePermissions> permissions(int id) async => RolePermissions.fromJson(
    (await _api.get('/console/campus-roles/$id/permissions')).data,
  );

  Future<String> savePermissions(int id, List<String> names) async =>
      (await _api.put(
        '/console/campus-roles/$id/permissions',
        body: {'permissions': names},
      )).message;

  Future<RoleFields> fields(int id) async => RoleFields.fromJson(
    (await _api.get('/console/campus-roles/$id/fields')).data,
  );

  Future<String> saveFields(int id, List<RoleFieldDef> fields) async =>
      (await _api.put(
        '/console/campus-roles/$id/fields',
        body: {
          'fields': [for (final (i, f) in fields.indexed) f.toJson(i + 1)],
        },
      )).message;
}

final rolesRepoProvider = Provider<CampusRolesRepository>(
  (ref) => CampusRolesRepository(ref.watch(apiProvider)),
);

final roleDetailProvider = FutureProvider.autoDispose.family<CampusRole, int>(
  (ref, id) => ref.watch(rolesRepoProvider).detail(id),
  retry: (_, _) => null,
);

final rolePermissionsProvider = FutureProvider.autoDispose
    .family<RolePermissions, int>(
      (ref, id) => ref.watch(rolesRepoProvider).permissions(id),
      retry: (_, _) => null,
    );

final roleFieldsProvider = FutureProvider.autoDispose.family<RoleFields, int>(
  (ref, id) => ref.watch(rolesRepoProvider).fields(id),
  retry: (_, _) => null,
);

final roleParentsProvider = FutureProvider.autoDispose
    .family<List<ParentRole>, ConsoleCampus>(
      (ref, c) => ref.watch(rolesRepoProvider).parents(c),
      retry: (_, _) => null,
    );
