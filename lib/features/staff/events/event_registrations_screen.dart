import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'events_data.dart';

/// The website's event Info page: who registered, and who attended. A role
/// with attendance permission can mark or clear attendance (marking may issue
/// the event certificate).
class EventRegistrationsScreen extends ConsumerStatefulWidget {
  const EventRegistrationsScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<EventRegistrationsScreen> createState() => _State();
}

class _State extends ConsumerState<EventRegistrationsScreen> {
  int? _busy;

  Future<void> _toggle(Map<String, dynamic> r, bool certificates) async {
    final marking = !asBool(r['attended']);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(marking ? 'Mark as attended?' : 'Clear attendance?'),
        content: Text(
          marking
              ? (certificates
                    ? 'This may issue an event certificate for this student.'
                    : 'This marks ${r['student']} as attended.')
              : 'This removes the attended mark.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(marking ? 'Mark attended' : 'Clear'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final regId = asInt(r['id'])!;
    setState(() => _busy = regId);
    try {
      final m = await ref
          .read(eventsRepoProvider)
          .toggleAttendance(widget.id, regId);
      if (!mounted) return;
      ref.invalidate(eventRegistrationsProvider(widget.id));
      showToast(context, m);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(eventRegistrationsProvider(widget.id));
    return Scaffold(
      appBar: async.value == null
          ? AppBar(title: const Text('Registrations'))
          : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        errorText: 'Could not load the registrations.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(eventRegistrationsProvider(widget.id)),
        data: _body,
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final event = asMap(d['event']);
    final stats = asMap(d['stats']);
    final rows = asMapList(d['registrations']);
    final canAttend = asBool(d['can_attend']);
    final certificates = asBool(event['certificate_enabled']);
    final cap = stats['capacity'];
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        ref.invalidate(eventRegistrationsProvider(widget.id));
        await ref.read(eventRegistrationsProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(
            title: 'Registrations',
            subtitle: '${event['title']}',
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.groups_rounded,
                      label: 'Registered',
                      value: '${stats['total'] ?? 0}',
                    ),
                    AdmDetail(
                      icon: Icons.how_to_reg_rounded,
                      label: 'Attended',
                      value: '${stats['attended'] ?? 0}',
                    ),
                    AdmDetail(
                      icon: Icons.event_seat_rounded,
                      label: 'Spots left',
                      value: cap == null
                          ? 'No limit'
                          : '${stats['spots_left']}',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nobody has registered yet.',
                      textAlign: TextAlign.center,
                      style: AdmText.small(),
                    ),
                  )
                else
                  for (final r in rows) ...[
                    _row(r, canAttend, certificates),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> r, bool canAttend, bool certificates) {
    final attended = asBool(r['attended']);
    final status = asStr(r['status']) ?? '';
    final contact = [
      if ((asStr(r['email']) ?? '').isNotEmpty) '${r['email']}',
      if ((asStr(r['phone']) ?? '').isNotEmpty) '${r['phone']}',
    ].join(' · ');
    return AdmPanel(
      children: [
        AdmRow(
          leading: const AdmIconTile(Icons.person_rounded),
          title: '${r['student']}',
          subtitle: [
            if (contact.isNotEmpty) contact,
            if ((asStr(r['campus']) ?? '').isNotEmpty) '${r['campus']}',
          ].join('\n'),
          footer: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              AdmBadge(
                status == 'registered'
                    ? 'Registered'
                    : status.replaceAll('_', ' '),
                tone: status == 'registered' ? AdmTone.ok : AdmTone.warn,
              ),
              if (attended)
                AdmBadge(
                  'Attended ${r['attended_at'] ?? ''}'.trim(),
                  tone: AdmTone.ok,
                ),
              if (asBool(r['has_certificate']))
                const AdmBadge('Certificate', tone: AdmTone.info),
            ],
          ),
          trailing: _busy == asInt(r['id'])
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Switch(
                  value: attended,
                  onChanged: canAttend ? (_) => _toggle(r, certificates) : null,
                ),
        ),
      ],
    );
  }
}
