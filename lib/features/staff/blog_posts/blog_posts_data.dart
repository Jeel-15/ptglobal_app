import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class BlogFilters {
  const BlogFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  BlogFilters copy({String? status, String? search}) =>
      BlogFilters(status: status ?? this.status, search: search ?? this.search);
}

/// What this login may do to blog posts (blog_post.add / edit / delete / approve / reject).
class BlogCan {
  const BlogCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.approve = false,
    this.reject = false,
  });
  factory BlogCan.fromJson(Map<String, dynamic> j) => BlogCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
    approve: asBool(j['approve']),
    reject: asBool(j['reject']),
  );
  final bool add;
  final bool edit;
  final bool delete;
  final bool approve;
  final bool reject;
}

class BlogPostsRepository {
  BlogPostsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(BlogFilters f, int page) async {
    final r = await _api.get(
      '/console/blog-posts',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['posts']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': BlogCan.fromJson(asMap(d['can'])),
        'statuses': asMapList(d['statuses']),
      },
    );
  }

  Future<Map<String, dynamic>> show(int id) async =>
      asMap(asMap((await _api.get('/console/blog-posts/$id')).data)['post']);

  /// Add (id null) or change. Pictures are paths picked on the phone, by the
  /// website's field name (grid pictures as `grid_images[0]`, `grid_images[1]`…).
  Future<String> save(
    int? id,
    Map<String, String> fields,
    Map<String, String> files,
  ) async => (await _api.upload(
    id == null ? '/console/blog-posts' : '/console/blog-posts/$id/update',
    fields: fields,
    files: files,
  )).message;

  Future<String> approve(int id) async =>
      (await _api.post('/console/blog-posts/$id/approve')).message;

  Future<String> reject(int id, String reason) async => (await _api.post(
    '/console/blog-posts/$id/reject',
    body: {'reason': reason},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/blog-posts/$id')).message;
}

final blogPostsRepoProvider = Provider<BlogPostsRepository>(
  (ref) => BlogPostsRepository(ref.watch(apiProvider)),
);

final blogPostProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(blogPostsRepoProvider).show(id),
      retry: (_, _) => null,
    );
