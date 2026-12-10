import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// Every master the website has a "view" permission for. The app can open a
/// master when the login holds `<perm>.view`; the server decides which.
const masterViewPermissions = {
  'board_type.view',
  'board.view',
  'medium.view',
  'stream.view',
  'grade.view',
  'section.view',
  'subject_type.view',
  'subject.view',
  'chapter.view',
  'topic.view',
  'sub_topic.view',
  'university_type.view',
  'university.view',
  'degree_level.view',
  'degree.view',
  'major.view',
  'semester.view',
  'country.view',
  'state.view',
  'district.view',
  'city.view',
  'bloom_level.view',
  'difficulty_band.view',
  'academic_year.view',
  'fee_setup.view',
};

class MastersRepository {
  MastersRepository(this._api);
  final ApiClient _api;

  /// The masters this login may view: key, label, group.
  Future<List<Map<String, dynamic>>> catalogue() async =>
      asMapList((await _api.get('/console/masters')).data['masters']);

  Future<PageResult<Map<String, dynamic>>> list(
    String key,
    String search,
    String status,
    int page,
  ) async {
    final r = await _api.get(
      '/console/masters/$key',
      query: {
        'page': page,
        if (search.isNotEmpty) 'search': search,
        if (status.isNotEmpty) 'status': status,
      },
    );
    return PageResult(
      asMapList(r.data['rows']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt((r.meta ?? const {})['total']) ?? 0,
        'has_status': asBool(r.data['has_status']),
      },
    );
  }
}

final mastersRepoProvider = Provider<MastersRepository>(
  (ref) => MastersRepository(ref.watch(apiProvider)),
);

final mastersCatalogueProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>(
      (ref) => ref.watch(mastersRepoProvider).catalogue(),
      retry: (_, _) => null,
    );
