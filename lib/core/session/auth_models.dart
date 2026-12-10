import '../config/env.dart';
import '../util/json.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.avatarUrl,
    this.role,
    this.roleKey,
    this.isStudent = false,
    this.isParent = false,
    this.needsOnboarding = false,
    this.isEducator = false,
    this.isJury = false,
    this.permissions = const {},
    this.schoolIds = const [],
    this.collegeIds = const [],
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? avatarUrl;
  final String? role;
  final String? roleKey;
  final bool isStudent;
  final bool isParent;

  /// Campus details incomplete (the website blocks until they are filled).
  final bool needsOnboarding;

  /// Teacher, Principal, HOD, Professor, School/College Admin.
  final bool isEducator;
  final bool isJury;

  /// What a non-student may do (empty for students). The server still checks
  /// every call; this only decides which screens to show.
  final Set<String> permissions;

  /// Schools / colleges this person manages.
  final List<int> schoolIds;
  final List<int> collegeIds;

  bool can(String permission) => permissions.contains(permission);

  /// Not a student: works for a school or college, or is a juror.
  bool get isStaff => !isStudent && !isParent;

  /// A juror: scores the upload-contest entries given to them.
  bool get isJuror => can('contest.jury_view') && can('contest.score');

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final p = name.trim().split(RegExp(r'\s+'));
    final a = p.first.isEmpty ? '?' : p.first[0];
    final b = p.length > 1 ? p.last[0] : '';
    return (a + b).toUpperCase();
  }

  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(
    id: asInt(j['id']) ?? 0,
    name: asStr(j['name']) ?? 'Student',
    email: asStr(j['email']),
    phone: asStr(j['phone']),
    avatarUrl: _photo(Env.media(asStr(j['avatar_url']))),
    role: asStr(j['role']),
    roleKey: asStr(j['role_key']),
    isStudent: asBool(j['is_student']),
    isParent: asBool(j['is_parent']),
    needsOnboarding: asBool(j['needs_onboarding']),
    isEducator: asBool(j['is_educator']),
    isJury: asBool(j['is_jury']),
    permissions: {
      if (j['permissions'] is List)
        for (final p in j['permissions'] as List) '$p',
    },
    schoolIds: _ids(asMap(j['campus'])['school_ids']),
    collegeIds: _ids(asMap(j['campus'])['college_ids']),
  );

  static List<int> _ids(Object? v) => [
    if (v is List)
      for (final x in v) ?asInt(x),
  ];

  /// The server's placeholder is an SVG, which cannot be decoded here: the
  /// initials are shown instead.
  static String? _photo(String? url) =>
      url == null || url.contains('default-avatar') ? null : url;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'phone': phone,
    'avatar_url': avatarUrl,
    'role': role,
    'role_key': roleKey,
    'is_student': isStudent,
    'is_parent': isParent,
    'needs_onboarding': needsOnboarding,
    'is_educator': isEducator,
    'is_jury': isJury,
    'permissions': permissions.toList(),
    'campus': {'school_ids': schoolIds, 'college_ids': collegeIds},
  };
}

class AuthResult {
  const AuthResult(this.token, this.user);
  final String token;
  final AuthUser user;
}
