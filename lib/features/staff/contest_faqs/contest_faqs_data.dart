import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do to contest FAQs (the website uses contest.add / edit / delete).
class FaqCan {
  const FaqCan({this.add = false, this.edit = false, this.delete = false});
  factory FaqCan.fromJson(Map<String, dynamic> j) => FaqCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class ContestFaqsRepository {
  ContestFaqsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/contest-faqs',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['faqs']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': FaqCan.fromJson(asMap(d['can'])),
        'types': asMapList(d['types']),
      },
    );
  }

  /// Add: one type with one or more question / answer pairs.
  Future<String> add(String type, List<Map<String, String>> faqs) async =>
      (await _api.post(
        '/console/contest-faqs',
        body: {'type': type, 'faqs': faqs},
      )).message;

  Future<String> update(int id, Map<String, dynamic> body) async =>
      (await _api.post('/console/contest-faqs/$id/update', body: body)).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/contest-faqs/$id')).message;
}

final contestFaqsRepoProvider = Provider<ContestFaqsRepository>(
  (ref) => ContestFaqsRepository(ref.watch(apiProvider)),
);
