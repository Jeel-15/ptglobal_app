import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (assessment_type.add / edit / delete).
class TypeCan {
  const TypeCan({this.add = false, this.edit = false, this.delete = false});
  factory TypeCan.fromJson(Map<String, dynamic> j) => TypeCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class AssessmentTypesRepository {
  AssessmentTypesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/assessment-types',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['types']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': TypeCan.fromJson(asMap(d['can'])),
      },
    );
  }

  Future<String> save(int? id, Map<String, dynamic> body) async =>
      (await _api.post(
        id == null
            ? '/console/assessment-types'
            : '/console/assessment-types/$id/update',
        body: body,
      )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/assessment-types/$id')).message;
}

final assessmentTypesRepoProvider = Provider<AssessmentTypesRepository>(
  (ref) => AssessmentTypesRepository(ref.watch(apiProvider)),
);
