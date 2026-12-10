import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (page_hero.add / edit / delete).
class PageHeroCan {
  const PageHeroCan({this.add = false, this.edit = false, this.delete = false});
  factory PageHeroCan.fromJson(Map<String, dynamic> j) => PageHeroCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

/// The website's pages a hero can be made for, and its default copy for each.
class PageHeroOptions {
  const PageHeroOptions(this.pages, this.defaults);
  final List<Map<String, dynamic>> pages;
  final Map<String, Map<String, dynamic>> defaults;
}

class PageHeroesRepository {
  PageHeroesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/page-heroes',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['heroes']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt((r.meta ?? const {})['total']) ?? 0,
        'free_pages': asInt(d['free_pages']) ?? 0,
        'can': PageHeroCan.fromJson(asMap(d['can'])),
      },
    );
  }

  Future<PageHeroOptions> options() async {
    final d = (await _api.get('/console/page-heroes/options')).data;
    return PageHeroOptions(asMapList(d['pages']), {
      for (final e in asMap(d['defaults']).entries) e.key: asMap(e.value),
    });
  }

  /// Add (id null) or change; [image] is a picture picked on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields, {
    String? image,
  }) async => (await _api.upload(
    id == null ? '/console/page-heroes' : '/console/page-heroes/$id/update',
    fields: fields,
    files: {'background_image': ?image},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/page-heroes/$id')).message;
}

final pageHeroesRepoProvider = Provider<PageHeroesRepository>(
  (ref) => PageHeroesRepository(ref.watch(apiProvider)),
);

final pageHeroOptionsProvider = FutureProvider.autoDispose<PageHeroOptions>(
  (ref) => ref.watch(pageHeroesRepoProvider).options(),
  retry: (_, _) => null,
);
