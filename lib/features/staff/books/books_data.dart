import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class BookFilters {
  const BookFilters({
    this.categoryId,
    this.status = '',
    this.fee = '',
    this.search = '',
  });
  final int? categoryId;
  final String status;
  final String fee;
  final String search;

  bool get any => categoryId != null || status.isNotEmpty || fee.isNotEmpty;

  BookFilters copy({
    Object? categoryId = _keep,
    String? status,
    String? fee,
    String? search,
  }) => BookFilters(
    categoryId: identical(categoryId, _keep)
        ? this.categoryId
        : categoryId as int?,
    status: status ?? this.status,
    fee: fee ?? this.fee,
    search: search ?? this.search,
  );

  static const _keep = Object();
}

/// What this login may do to books (book.add / edit / delete, purchase history).
class BookCan {
  const BookCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.purchases = false,
  });
  factory BookCan.fromJson(Map<String, dynamic> j) => BookCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
    purchases: asBool(j['purchases']),
  );
  final bool add;
  final bool edit;
  final bool delete;
  final bool purchases;
}

/// What the filters and the form pick from, sent with the list.
class BookLists {
  const BookLists({
    this.feeTypes = const [],
    this.statuses = const [],
    this.categories = const [],
    this.grades = const [],
    this.subjects = const [],
  });
  final List<Map<String, dynamic>> feeTypes;
  final List<Map<String, dynamic>> statuses;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> grades;
  final List<Map<String, dynamic>> subjects;
}

class BooksRepository {
  BooksRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(BookFilters f, int page) async {
    final r = await _api.get(
      '/console/books',
      query: {
        'page': page,
        if (f.categoryId != null) 'category_id': f.categoryId,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.fee.isNotEmpty) 'fee_type': f.fee,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['books']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': BookCan.fromJson(asMap(d['can'])),
        'lists': BookLists(
          feeTypes: asMapList(d['fee_types']),
          statuses: asMapList(d['statuses']),
          categories: asMapList(d['categories']),
          grades: asMapList(d['grades']),
          subjects: asMapList(d['subjects']),
        ),
      },
    );
  }

  Future<Map<String, dynamic>> show(int id) async =>
      asMap(asMap((await _api.get('/console/books/$id')).data)['book']);

  /// Add (id null) or change; the cover picture and the PDF are paths picked
  /// on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields,
    Map<String, String> files,
  ) async => (await _api.upload(
    id == null ? '/console/books' : '/console/books/$id/update',
    fields: fields,
    files: files,
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/books/$id')).message;

  Future<PageResult<Map<String, dynamic>>> purchases(
    int id,
    String search,
    int page,
  ) async {
    final r = await _api.get(
      '/console/books/$id/purchases',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['purchases']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {'book': asMap(d['book']), 'stats': asMap(d['stats'])},
    );
  }
}

final booksRepoProvider = Provider<BooksRepository>(
  (ref) => BooksRepository(ref.watch(apiProvider)),
);

final bookProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(booksRepoProvider).show(id),
      retry: (_, _) => null,
    );
