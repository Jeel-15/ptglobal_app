import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (certificate_template.add / edit / delete).
class TemplateCan {
  const TemplateCan({this.add = false, this.edit = false, this.delete = false});
  factory TemplateCan.fromJson(Map<String, dynamic> j) => TemplateCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

class CertificateTemplatesRepository {
  CertificateTemplatesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/certificate-templates',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['templates']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': TemplateCan.fromJson(asMap(d['can'])),
        'orientations': asMapList(d['orientations']),
        'holders': asMapList(d['holders']),
      },
    );
  }

  /// Add (id null) or change; [background] is a picture picked on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields, {
    String? background,
  }) async => (await _api.upload(
    id == null
        ? '/console/certificate-templates'
        : '/console/certificate-templates/$id/update',
    fields: fields,
    files: {'background': ?background},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/certificate-templates/$id')).message;
}

final certificateTemplatesRepoProvider =
    Provider<CertificateTemplatesRepository>(
      (ref) => CertificateTemplatesRepository(ref.watch(apiProvider)),
    );
