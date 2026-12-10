import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/paged.dart';
import '../../../core/providers.dart';
import '../../../core/util/json.dart';

class EventFilters {
  const EventFilters({this.status = '', this.search = ''});
  final String status;
  final String search;
  EventFilters copy({String? status, String? search}) => EventFilters(
    status: status ?? this.status,
    search: search ?? this.search,
  );
}

/// What this login may do to events (event.add / edit / delete, registrations, attendance).
class EventCan {
  const EventCan({
    this.add = false,
    this.edit = false,
    this.delete = false,
    this.registrations = false,
    this.attendance = false,
  });
  factory EventCan.fromJson(Map<String, dynamic> j) => EventCan(
    add: asBool(j['add']),
    edit: asBool(j['edit']),
    delete: asBool(j['delete']),
    registrations: asBool(j['registrations']),
    attendance: asBool(j['attendance']),
  );
  final bool add;
  final bool edit;
  final bool delete;
  final bool registrations;
  final bool attendance;
}

/// What the form picks from, sent with the list.
class EventLists {
  const EventLists({
    this.feeTypes = const [],
    this.statuses = const [],
    this.templates = const [],
  });
  final List<Map<String, dynamic>> feeTypes;
  final List<Map<String, dynamic>> statuses;
  final List<Map<String, dynamic>> templates;
}

class EventsRepository {
  EventsRepository(this._api);
  final ApiClient _api;

  Future<PageResult<Map<String, dynamic>>> list(
    EventFilters f,
    int page,
  ) async {
    final r = await _api.get(
      '/console/events',
      query: {
        'page': page,
        if (f.status.isNotEmpty) 'status': f.status,
        if (f.search.isNotEmpty) 'search': f.search,
      },
    );
    final d = r.data;
    return PageResult(
      asMapList(d['events']),
      asInt((r.meta ?? const {})['last_page']) ?? 1,
      {
        'counts': asMap(d['counts']),
        'can': EventCan.fromJson(asMap(d['can'])),
        'lists': EventLists(
          feeTypes: asMapList(d['fee_types']),
          statuses: asMapList(d['statuses']),
          templates: asMapList(d['certificate_templates']),
        ),
      },
    );
  }

  Future<Map<String, dynamic>> show(int id) async =>
      asMap(asMap((await _api.get('/console/events/$id')).data)['event']);

  /// Add (id null) or change; pictures are paths picked on the phone.
  Future<String> save(
    int? id,
    Map<String, String> fields,
    Map<String, String> files,
  ) async => (await _api.upload(
    id == null ? '/console/events' : '/console/events/$id/update',
    fields: fields,
    files: files,
  )).message;

  Future<String> delete(int id) async =>
      (await _api.delete('/console/events/$id')).message;

  Future<Map<String, dynamic>> registrations(int id) async =>
      asMap((await _api.get('/console/events/$id/registrations')).data);

  /// Mark attended or clear it; returns the server's message.
  Future<String> toggleAttendance(int id, int registrationId) async =>
      (await _api.post(
        '/console/events/$id/registrations/$registrationId/attendance',
      )).message;
}

final eventsRepoProvider = Provider<EventsRepository>(
  (ref) => EventsRepository(ref.watch(apiProvider)),
);

final eventProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(eventsRepoProvider).show(id),
      retry: (_, _) => null,
    );

final eventRegistrationsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>(
      (ref, id) => ref.watch(eventsRepoProvider).registrations(id),
      retry: (_, _) => null,
    );
