import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

/// What this login may do (email_template.add / edit / delete).
class EmailTemplateCan {
  const EmailTemplateCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
  });
  factory EmailTemplateCan.fromJson(Map<String, dynamic> j) => EmailTemplateCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
  );
  final bool add;
  final bool edit;
  final bool delete;
}

/// The event codes and the {{variables}} the website's form offers.
class EmailTemplateOptions {
  const EmailTemplateOptions(this.triggers, this.groups, this.byTrigger);
  final List<Map<String, dynamic>> triggers; // code, label
  final List<Map<String, dynamic>> groups; // key, label, vars [(key,label)]
  final Map<String, List<String>> byTrigger;
}

class EmailTemplatesRepository {
  EmailTemplatesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(String search, int page) async {
    final r = await _api.get(
      '/console/email-templates',
      query: {'page': page, if (search.isNotEmpty) 'search': search},
    );
    final d = r.data;
    return PageResult(
      asMapList(d['templates']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'total': asInt(d['total']) ?? 0,
        'can': EmailTemplateCan.fromJson(asMap(d['can'])),
      },
    );
  }

  Future<EmailTemplateOptions> options() async {
    final d = (await _api.get('/console/email-templates/options')).data;
    return EmailTemplateOptions(
      asMapList(d['triggers']),
      asMapList(d['groups']),
      {
        for (final e in asMap(d['by_trigger']).entries)
          e.key: [for (final k in (e.value as List? ?? const [])) '$k'],
      },
    );
  }

  /// The whole template (the list holds no body).
  Future<Map<String, dynamic>> show(int id) async =>
      asMap((await _api.get('/console/email-templates/$id')).data['template']);

  /// Add (id null) or change; [attachment] is a file picked on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields, {
    String? attachment,
  }) async => (await _api.upload(
    id == null
        ? '/console/email-templates'
        : '/console/email-templates/$id/update',
    fields: fields,
    files: {'attachment': ?attachment},
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/email-templates/$id')).message;
}

final emailTemplatesRepoProvider = Provider<EmailTemplatesRepository>(
  (ref) => EmailTemplatesRepository(ref.watch(apiProvider)),
);

final emailTemplateOptionsProvider =
    FutureProvider.autoDispose<EmailTemplateOptions>(
      (ref) => ref.watch(emailTemplatesRepoProvider).options(),
      retry: (_, _) => null,
    );

final emailTemplateProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(emailTemplatesRepoProvider).show(id),
      retry: (_, _) => null,
    );
