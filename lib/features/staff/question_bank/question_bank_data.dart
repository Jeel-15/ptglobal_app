import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../../profile/profile_repository.dart' show Opt;
import '../students/students_data.dart' show ImportResult;

class QuestionFilters {
  const QuestionFilters({
    this.status = '',
    this.type = '',
    this.track = '',
    this.search = '',
  });
  final String status;
  final String type;
  final String track;
  final String search;

  QuestionFilters copy({
    String? status,
    String? type,
    String? track,
    String? search,
  }) => QuestionFilters(
    status: status ?? this.status,
    type: type ?? this.type,
    track: track ?? this.track,
    search: search ?? this.search,
  );

  bool get any => type.isNotEmpty || track.isNotEmpty || search.isNotEmpty;
}

/// What this login may do in the Question bank (question.add / edit / delete / import).
class QuestionCan {
  const QuestionCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.import = false,
  });
  factory QuestionCan.fromJson(Map<String, dynamic> j) => QuestionCan(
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

class QuestionBankRepository {
  QuestionBankRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    QuestionFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/question-bank',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'publish_status': f.status,
        if (f.type.isNotEmpty) 'type': f.type,
        if (f.track.isNotEmpty) 'academic_track': f.track,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['questions']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': QuestionCan.fromJson(asMap(d['can'])),
        'sample_url': asStr(d['sample_url']),
      },
    );
  }

  Future<Map<String, dynamic>> options() async =>
      (await _api.get('/console/question-bank/options')).data;

  Future<Map<String, dynamic>> show(int id) async =>
      (await _api.get('/console/question-bank/$id')).data;

  Future<Map<String, dynamic>> analytics(int id) async =>
      (await _api.post('/console/question-bank/$id/analytics')).data;

  /// Topics, sub-topics, bloom levels and difficulty bands (the website's own lists).
  Future<List<Opt>> lookup(String kind, Map<String, dynamic> query) async {
    final r = await _api.get(
      '/console/question-bank/lookup/$kind',
      query: query,
    );
    return [
      for (final j in asMapList(r.data['results']))
        if (asInt(j['id']) != null)
          Opt(asInt(j['id'])!, asStr(j['text']) ?? ''),
    ];
  }

  /// Add (id null) or change a question. Arrays travel as JSON text so the
  /// same multipart call can carry option images and the media file.
  Future<String> save(
    int? id,
    Map<String, dynamic> fields,
    Map<String, String> files,
  ) async => (await _api.upload(
    id == null ? '/console/question-bank' : '/console/question-bank/$id/update',
    fields: fields,
    files: files,
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/question-bank/$id')).message;

  Future<ImportResult> import(String path, String name) async {
    final r = await _api.upload(
      '/console/question-bank/import',
      field: 'csv_file',
      filePath: path,
      fileName: name,
    );
    return ImportResult.fromJson(r.data, r.message);
  }
}

final questionBankRepoProvider = Provider<QuestionBankRepository>(
  (ref) => QuestionBankRepository(ref.watch(apiProvider)),
);

final questionOptionsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>(
      (ref) => ref.watch(questionBankRepoProvider).options(),
      retry: (_, _) => null,
    );

final questionDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(questionBankRepoProvider).show(id),
      retry: (_, _) => null,
    );
