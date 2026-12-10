import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class ArtInquiriesRepository {
  ArtInquiriesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/art-inquiries',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['inquiries']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt((r.meta ?? const {})['total']) ?? 0,
        'can_delete': asBool(asMap(d['can'])['delete']),
      },
    );
  }

  Future<String> delete(int id) async =>
      (await _api.delete('/console/art-inquiries/$id')).message;
}

final artInquiriesRepoProvider = Provider<ArtInquiriesRepository>(
  (ref) => ArtInquiriesRepository(ref.watch(apiProvider)),
);
