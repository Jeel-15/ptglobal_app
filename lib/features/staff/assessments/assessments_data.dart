import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class AssessmentFilters {
  const AssessmentFilters({this.typeId, this.status = '', this.search = ''});
  final int? typeId;
  final String status;
  final String search;
  AssessmentFilters copy({
    Object? typeId = _keep,
    String? status,
    String? search,
  }) => AssessmentFilters(
    typeId: identical(typeId, _keep) ? this.typeId : typeId as int?,
    status: status ?? this.status,
    search: search ?? this.search,
  );
  static const _keep = Object();
}

/// What this login may do (assessment.add / edit / delete).
class AssessmentCan {
  const AssessmentCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
  });
  factory AssessmentCan.fromJson(Map<String, dynamic> j) => AssessmentCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

/// What the add / edit form picks from.
class AssessmentOptions {
  const AssessmentOptions({
    this.types = const [],
    this.strategies = const [],
    this.defaultStrategy = 'best',
    this.books = const [],
    this.templates = const [],
  });
  final List<Map<String, dynamic>> types;
  final List<Map<String, dynamic>> strategies;
  final String defaultStrategy;
  final List<Map<String, dynamic>> books;
  final List<Map<String, dynamic>> templates;
}

/// The Manage page: the assessment, its chapter choices and reading materials.
class AssessmentManage {
  const AssessmentManage({
    required this.assessment,
    required this.can,
    required this.chapters,
    required this.materials,
  });
  final Map<String, dynamic> assessment;
  final AssessmentCan can;
  final List<Map<String, dynamic>> chapters;
  final List<Map<String, dynamic>> materials;
}

class AssessmentsRepository {
  AssessmentsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    AssessmentFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/assessments',
      query: {
        'page': page,
        if (f.typeId != null) 'type_id': f.typeId,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['assessments']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': AssessmentCan.fromJson(asMap(d['can'])),
        'types': asMapList(d['types']),
      },
    );
  }

  Future<AssessmentOptions> options() async {
    final d = (await _api.get('/console/assessments/options')).data;
    return AssessmentOptions(
      types: asMapList(d['types']),
      strategies: asMapList(d['strategies']),
      defaultStrategy: asStr(d['default_strategy']) ?? 'best',
      books: asMapList(d['books']),
      templates: asMapList(d['certificate_templates']),
    );
  }

  Future<Map<String, dynamic>> show(int id) async =>
      asMap((await _api.get('/console/assessments/$id')).data['assessment']);

  Future<AssessmentManage> manage(int id) async {
    final d = (await _api.get('/console/assessments/$id/manage')).data;
    return AssessmentManage(
      assessment: asMap(d['assessment']),
      can: AssessmentCan.fromJson(asMap(d['can'])),
      chapters: asMapList(d['chapters']),
      materials: asMapList(d['materials']),
    );
  }

  /// Add (id null) or change; returns the id and the website's message.
  Future<(int?, String)> save(int? id, Map<String, dynamic> body) async {
    final r = await _api.post(
      id == null ? '/console/assessments' : '/console/assessments/$id/update',
      body: body,
    );
    return (asInt(asMap(r.data)['id']) ?? id, r.message);
  }

  Future<String> delete(int id) async =>
      (await _api.delete('/console/assessments/$id')).message;

  Future<String> saveChapters(int id, List<int> chapterIds) async =>
      (await _api.post(
        '/console/assessments/$id/chapters',
        body: {'chapter_ids': chapterIds},
      )).message;

  Future<String> publish(int id, bool publish) async => (await _api.post(
    '/console/assessments/$id/${publish ? 'publish' : 'unpublish'}',
  )).message;

  Future<PageResult<Map<String, dynamic>>> questions(
    int id,
    String search,
    int page,
  ) async {
    final r = await _api.get(
      '/console/assessments/$id/questions',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    return PageResult(
      asMapList(r.data['questions']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt((r.meta ?? const {})['total']) ?? 0,
        'can': AssessmentCan.fromJson(asMap(r.data['can'])),
      },
    );
  }

  Future<PageResult<Map<String, dynamic>>> bank(
    int id,
    String search,
    int? chapterId,
    int page,
  ) async {
    final r = await _api.get(
      '/console/assessments/$id/bank',
      query: {
        'page': page,
        if (search.isNotEmpty) 'search': search,
        'chapter_id': ?chapterId,
      },
    );
    return PageResult(
      asMapList(r.data['questions']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {'total': asInt((r.meta ?? const {})['total']) ?? 0},
    );
  }

  Future<String> attach(int id, List<int> questionIds) async =>
      (await _api.post(
        '/console/assessments/$id/questions/attach',
        body: {'question_ids': questionIds},
      )).message;

  Future<String> detach(int id, int questionId) async => (await _api.post(
    '/console/assessments/$id/questions/detach',
    body: {'question_id': questionId},
  )).message;

  /// [marks] null = use the question's own marks.
  Future<String> setMarks(int id, int questionId, double? marks) async =>
      (await _api.post(
        '/console/assessments/$id/questions/marks',
        body: {'question_id': questionId, 'marks_override': marks},
      )).message;

  Future<String> addMaterial(
    int id, {
    required String title,
    String? url,
    String? filePath,
  }) async => (await _api.upload(
    '/console/assessments/$id/materials',
    fields: {
      'title': title,
      if (url != null && url.isNotEmpty) 'external_url': url,
    },
    files: {'file': ?filePath},
  )).message;

  Future<String> deleteMaterial(int id, int materialId) async =>
      (await _api.delete(
        '/console/assessments/$id/materials/$materialId',
      )).message;
}

final assessmentsRepoProvider = Provider<AssessmentsRepository>(
  (ref) => AssessmentsRepository(ref.watch(apiProvider)),
);

final assessmentOptionsProvider = FutureProvider.autoDispose<AssessmentOptions>(
  (ref) => ref.watch(assessmentsRepoProvider).options(),
  retry: (_, _) => null,
);

final assessmentProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(assessmentsRepoProvider).show(id),
      retry: (_, _) => null,
    );

final assessmentManageProvider = FutureProvider.autoDispose
    .family<AssessmentManage, int>(
      (ref, id) => ref.watch(assessmentsRepoProvider).manage(id),
      retry: (_, _) => null,
    );
