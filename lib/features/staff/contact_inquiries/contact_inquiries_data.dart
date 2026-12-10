import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class InquiryFilters {
  const InquiryFilters({this.status = '', this.subject = '', this.search = ''});
  final String status;
  final String subject;
  final String search;
  InquiryFilters copy({String? status, String? subject, String? search}) =>
      InquiryFilters(
        status: status ?? this.status,
        subject: subject ?? this.subject,
        search: search ?? this.search,
      );
}

/// What this login may do (contact_inquiry.edit / delete).
class InquiryCan {
  const InquiryCan({this.edit = false, this.delete = false});
  factory InquiryCan.fromJson(Map<String, dynamic> j) =>
      InquiryCan(edit: asBool(j['edit']), delete: asBool(j['delete']));
  final bool edit;
  final bool delete;
}

class ContactInquiriesRepository {
  ContactInquiriesRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    InquiryFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/contact-inquiries',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.subject.isNotEmpty) 'subject': f.subject,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['inquiries']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': InquiryCan.fromJson(asMap(d['can'])),
        'statuses': asMapList(d['statuses']),
        'subjects': asMapList(d['subjects']),
      },
    );
  }

  /// One inquiry; opening a New one marks it Read for a role that may edit.
  Future<Map<String, dynamic>> show(int id) async =>
      asMap((await _api.get('/console/contact-inquiries/$id')).data['inquiry']);

  Future<String> update(int id, String status, String note) async =>
      (await _api.post(
        '/console/contact-inquiries/$id/update',
        body: {'status': status, 'admin_note': note},
      )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/contact-inquiries/$id')).message;
}

final contactInquiriesRepoProvider = Provider<ContactInquiriesRepository>(
  (ref) => ContactInquiriesRepository(ref.watch(apiProvider)),
);

final contactInquiryProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(contactInquiriesRepoProvider).show(id),
      retry: (_, _) => null,
    );
