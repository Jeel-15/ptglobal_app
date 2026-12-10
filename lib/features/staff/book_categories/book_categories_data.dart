import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (book_category.add / edit / delete).
class BookCategoryCan {
  const BookCategoryCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
  });
  factory BookCategoryCan.fromJson(Map<String, dynamic> j) => BookCategoryCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class BookCategoriesRepository {
  BookCategoriesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/book-categories',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['categories']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': BookCategoryCan.fromJson(asMap(d['can'])),
      },
    );
  }

  Future<String> save(int? id, Map<String, dynamic> body) async => id == null
      ? (await _api.post('/console/book-categories', body: body)).message
      : (await _api.post(
          '/console/book-categories/$id/update',
          body: body,
        )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/book-categories/$id')).message;
}

final bookCategoriesRepoProvider = Provider<BookCategoriesRepository>(
  (ref) => BookCategoriesRepository(ref.watch(apiProvider)),
);
