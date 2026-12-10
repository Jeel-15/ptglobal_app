import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../students/students_data.dart' show ImportResult;

class LevelFilters {
  const LevelFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  LevelFilters copy({String? status, String? search}) => LevelFilters(
    status: status ?? this.status,
    search: search ?? this.search,
  );
}

/// What this login may do to quiz levels (quiz_level.add / edit / delete / import).
class LevelCan {
  const LevelCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.import = false,
  });
  factory LevelCan.fromJson(Map<String, dynamic> j) => LevelCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
    import: asBool(j['import']),
  );
  final bool add;
  final bool edit;
  final bool delete;
  final bool import;
}

class QuizLevelsRepository {
  QuizLevelsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    LevelFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/quiz-levels',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['levels']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': LevelCan.fromJson(asMap(d['can'])),
        'certificates': asMapList(d['certificates']),
        'top_n_scopes': asMapList(d['top_n_scopes']),
        'sample_url': asStr(d['sample_url']),
      },
    );
  }

  Future<String> save(int? id, Map<String, dynamic> body) async => id == null
      ? (await _api.post('/console/quiz-levels', body: body)).message
      : (await _api.post(
          '/console/quiz-levels/$id/update',
          body: body,
        )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/quiz-levels/$id')).message;

  Future<ImportResult> import(String path, String name) async {
    final r = await _api.upload(
      '/console/quiz-levels/import',
      field: 'csv_file',
      filePath: path,
      fileName: name,
    );
    return ImportResult.fromJson(r.data, r.message);
  }
}

final quizLevelsRepoProvider = Provider<QuizLevelsRepository>(
  (ref) => QuizLevelsRepository(ref.watch(apiProvider)),
);
