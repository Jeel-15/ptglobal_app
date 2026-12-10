import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';
import '../students/students_data.dart' show ImportResult;

class CategoryFilters {
  const CategoryFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  CategoryFilters copy({String? status, String? search}) => CategoryFilters(
    status: status ?? this.status,
    search: search ?? this.search,
  );
}

/// What this login may do to contest categories (contest_category.add / edit / delete / import).
class CategoryCan {
  const CategoryCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.import = false,
  });
  factory CategoryCan.fromJson(Map<String, dynamic> j) => CategoryCan(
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

/// What the form picks from: grades and degree levels (UG / PG listed once).
class CategoryOptions {
  const CategoryOptions({
    required this.audiences,
    required this.grades,
    required this.degreeLevels,
  });
  final List<Map<String, dynamic>> audiences;
  final List<Map<String, dynamic>> grades;
  final List<Map<String, dynamic>> degreeLevels;
}

class ContestCategoriesRepository {
  ContestCategoriesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    CategoryFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/contest-categories',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['categories']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': CategoryCan.fromJson(asMap(d['can'])),
        'sample_url': asStr(d['sample_url']),
      },
    );
  }

  Future<Map<String, dynamic>> show(int id) async => asMap(
    asMap((await _api.get('/console/contest-categories/$id')).data)['category'],
  );

  Future<CategoryOptions> options() async {
    final d = (await _api.get('/console/contest-categories/options')).data;
    return CategoryOptions(
      audiences: asMapList(d['audiences']),
      grades: asMapList(d['grades']),
      degreeLevels: asMapList(d['degree_levels']),
    );
  }

  Future<String> save(int? id, Map<String, dynamic> body) async => id == null
      ? (await _api.post('/console/contest-categories', body: body)).message
      : (await _api.post(
          '/console/contest-categories/$id/update',
          body: body,
        )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/contest-categories/$id')).message;

  Future<ImportResult> import(String path, String name) async {
    final r = await _api.upload(
      '/console/contest-categories/import',
      field: 'csv_file',
      filePath: path,
      fileName: name,
    );
    return ImportResult.fromJson(r.data, r.message);
  }
}

final contestCategoriesRepoProvider = Provider<ContestCategoriesRepository>(
  (ref) => ContestCategoriesRepository(ref.watch(apiProvider)),
);

final categoryOptionsProvider = FutureProvider.autoDispose<CategoryOptions>(
  (ref) => ref.watch(contestCategoriesRepoProvider).options(),
  retry: (_, _) => null,
);

final categoryDetailProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contestCategoriesRepoProvider).show(id),
      retry: (_, _) => null,
    );
