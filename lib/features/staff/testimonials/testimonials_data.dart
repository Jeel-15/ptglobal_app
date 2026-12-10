import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (testimonial.add / edit / delete).
class TestimonialCan {
  const TestimonialCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
  });
  factory TestimonialCan.fromJson(Map<String, dynamic> j) => TestimonialCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class TestimonialsRepository {
  TestimonialsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    String kind,
    String search,
    int page,
  ) async {
    final r = await _api.get(
      '/console/testimonials',
      query: {
        'page': page,
        if (kind.isNotEmpty) 'kind': kind,
        if (search.isNotEmpty) 'search': search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['testimonials']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': TestimonialCan.fromJson(asMap(d['can'])),
      },
    );
  }

  /// Add (id null) or change; [image] is a picture picked on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields, {
    String? image,
  }) async => (await _api.upload(
    id == null ? '/console/testimonials' : '/console/testimonials/$id/update',
    fields: fields,
    files: {'image': ?image},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/testimonials/$id')).message;
}

final testimonialsRepoProvider = Provider<TestimonialsRepository>(
  (ref) => TestimonialsRepository(ref.watch(apiProvider)),
);
