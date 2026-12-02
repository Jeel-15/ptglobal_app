import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../../core/session/auth_models.dart';

class Opt {
  const Opt(this.id, this.text);
  final int id;
  final String text;
}

class ProfileData {
  const ProfileData({
    required this.user,
    required this.student,
    required this.completionPercent,
    required this.completionLabel,
    required this.missing,
    this.campusLine,
  });
  final AuthUser user;
  final Map<String, dynamic> student; // empty when no student record
  final int completionPercent;
  final String completionLabel;
  final List<String> missing;
  final String? campusLine;

  bool get hasStudent => student.isNotEmpty;
  bool get isSchool => asStr(student['track']) == 'school';

  String? name(String key) => asStr(asMap(student[key])['name']);
  int? id(String key) => asInt(student[key]);

  factory ProfileData.fromData(Map<String, dynamic> d) {
    final comp = asMap(d['completion']);
    return ProfileData(
      user: AuthUser.fromJson(asMap(d['user'])),
      student: asMap(d['student']),
      completionPercent: asInt(comp['percent']) ?? 0,
      completionLabel: asStr(comp['label']) ?? '',
      missing: [
        for (final e in asMap(comp['items']).entries)
          if (e.value == false) e.key,
      ],
      campusLine: asStr(d['campus_line']),
    );
  }
}

/// S2 profile + S8 masters (cascading pickers).
class ProfileRepository {
  ProfileRepository(this._api);
  final ApiClient _api;

  Future<ProfileData> get() async =>
      ProfileData.fromData((await _api.get('/profile')).data);

  Future<ProfileData> update(Map<String, dynamic> body) async =>
      ProfileData.fromData((await _api.put('/profile', body: body)).data);

  Future<AuthUser> uploadAvatar(String path) async {
    final r = await _api.upload(
      '/profile/avatar',
      field: 'avatar',
      filePath: path,
    );
    return AuthUser.fromJson(asMap(r.data['user'] ?? r.data));
  }

  Future<void> removeAvatar() => _api.delete('/profile/avatar');

  /// `GET /masters/<path>` -> `data.results[] { id, text }`.
  Future<List<Opt>> options(String path, [Map<String, dynamic>? query]) async {
    final r = await _api.get('/masters/$path', query: query);
    return [
      for (final j in asMapList(r.data['results']))
        if (asInt(j['id']) != null)
          Opt(asInt(j['id'])!, asStr(j['text']) ?? asStr(j['name']) ?? ''),
    ];
  }
}

final profileRepoProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(apiProvider)),
);

final profileProvider = FutureProvider<ProfileData>(
  (ref) => ref.watch(profileRepoProvider).get(),
);

String? avatarOf(String? url) => Env.media(url);
