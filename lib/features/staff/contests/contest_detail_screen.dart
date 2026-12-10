import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_form_screen.dart';
import 'contest_questions_screen.dart';
import 'contests_data.dart';
import 'jury_screen.dart';
import 'registrations_screen.dart';
import 'contest_entries_screen.dart';
import 'ceremony_screen.dart';

/// One contest as the website shows it. Status change and Delete show only
/// when the role has contest.edit / contest.delete.
class ContestDetailScreen extends ConsumerStatefulWidget {
  const ContestDetailScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<ContestDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<ContestDetailScreen> {
  bool _busy = false;

  static const _states = [
    ('draft', 'Draft', 'Hidden from students'),
    ('open', 'Open', 'Students can register'),
    ('closed', 'Closed', 'Registration is over'),
  ];

  static AdmTone _tone(String l) => switch (l) {
    'open' => AdmTone.ok,
    'closed' => AdmTone.neutral,
    _ => AdmTone.warn,
  };

  Future<void> _run(Future<String> Function() job, {bool pop = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await job();
      if (!mounted) return;
      showToast(context, message);
      if (pop) {
        Navigator.of(context).pop(true);
        return;
      }
      ref.invalidate(contestDetailProvider(widget.id));
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickStatus(ContestDetail d) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Change status'),
            ),
            for (final s in _states)
              ListTile(
                title: Text(s.$2),
                subtitle: Text(s.$3),
                trailing: s.$1 == d.row.lifecycle
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, s.$1),
              ),
          ],
        ),
      ),
    );
    if (pick == null || pick == d.row.lifecycle || !mounted) return;
    await _run(() => ref.read(contestsRepoProvider).setStatus(widget.id, pick));
  }

  Future<void> _delete(ContestDetail d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this contest?'),
        content: Text('"${d.row.name}" will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(contestsRepoProvider).delete(widget.id),
      pop: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contestDetailProvider(widget.id));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Contest')) : null,
      body: AsyncView<ContestDetail>(
        value: async,
        data: _body,
        errorText: 'Could not load this contest.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestDetailProvider(widget.id)),
      ),
    );
  }

  Future<void> _edit() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ContestFormScreen(id: widget.id)),
    );
    if (done == true && mounted) {
      ref.invalidate(contestDetailProvider(widget.id));
    }
  }

  void _open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Widget _entries(
    ContestDetail d,
    EntriesTab tab,
    IconData icon,
    String title,
  ) => AdmRow(
    icon: icon,
    title: title,
    onTap: () =>
        _open(ContestEntriesScreen(id: widget.id, name: d.row.name, tab: tab)),
  );

  static String _or(String v) => v.trim().isEmpty ? '—' : v;

  Widget _body(ContestDetail d) {
    final r = d.row;
    final s = d.stats;
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        ref.invalidate(contestDetailProvider(widget.id));
        await ref.read(contestDetailProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(
            title: 'Contest',
            bottom: 22,
            actions: [
              if (d.can.edit)
                IconButton(
                  tooltip: 'Edit contest',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: _edit,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                children: [
                  Text(
                    r.name,
                    textAlign: TextAlign.center,
                    style: AdmText.hero(),
                  ),
                  if ((r.code ?? '').isNotEmpty)
                    Text(r.code!, style: AdmText.small(Adm.onNavySoft)),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      AdmBadge(r.lifecycleLabel, tone: _tone(r.lifecycle)),
                      AdmBadge(r.typeLabel),
                      AdmBadge(r.feeLabel),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.can.edit || d.can.delete) ...[
                  const SizedBox(height: 16),
                  AdmPanel(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (d.can.edit)
                            Expanded(
                              child: AdmAction(
                                icon: Icons.swap_horiz_rounded,
                                label: 'Status',
                                onTap: () => _pickStatus(d),
                              ),
                            ),
                          if (d.can.delete)
                            Expanded(
                              child: AdmAction(
                                icon: Icons.delete_outline_rounded,
                                label: 'Delete',
                                onTap: () => _delete(d),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
                if (d.tab('registrations') ||
                    d.tab('attempts') ||
                    d.tab('submissions') ||
                    d.tab('results') ||
                    d.tab('certificates') ||
                    d.tab('ceremony') ||
                    (d.isUpload && d.tab('jury')) ||
                    (!d.isUpload && d.tab('questions'))) ...[
                  const AdmHeading('Sections'),
                  AdmPanel(
                    divided: true,
                    children: [
                      if (d.tab('registrations'))
                        AdmRow(
                          icon: Icons.how_to_reg_rounded,
                          title: 'Registrations',
                          subtitle: '${s.n('registrations')} registered',
                          onTap: () => _open(
                            RegistrationsScreen(id: widget.id, name: r.name),
                          ),
                        ),
                      if (!d.isUpload && d.tab('attempts'))
                        _entries(
                          d,
                          EntriesTab.attempts,
                          Icons.quiz_rounded,
                          'Quiz attempts',
                        ),
                      if (d.isUpload && d.tab('submissions'))
                        _entries(
                          d,
                          EntriesTab.submissions,
                          Icons.collections_rounded,
                          'Submissions',
                        ),
                      if (d.tab('results'))
                        _entries(
                          d,
                          EntriesTab.results,
                          Icons.leaderboard_rounded,
                          'Results',
                        ),
                      if (!d.isUpload && d.tab('questions'))
                        AdmRow(
                          icon: Icons.help_center_rounded,
                          title: 'Questions',
                          onTap: () => _open(
                            ContestQuestionsScreen(id: widget.id, name: r.name),
                          ),
                        ),
                      if (d.isUpload && d.tab('jury'))
                        AdmRow(
                          icon: Icons.gavel_rounded,
                          title: 'Jury',
                          onTap: () =>
                              _open(JuryScreen(id: widget.id, name: r.name)),
                        ),
                      if (d.tab('ceremony'))
                        AdmRow(
                          icon: Icons.celebration_rounded,
                          title: 'Ceremony',
                          onTap: () => _open(
                            CeremonyScreen(id: widget.id, name: r.name),
                          ),
                        ),
                      if (d.tab('certificates'))
                        _entries(
                          d,
                          EntriesTab.certificates,
                          Icons.workspace_premium_rounded,
                          'Certificates',
                        ),
                    ],
                  ),
                ],
                const AdmHeading('Numbers'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.how_to_reg_rounded,
                      label: 'Registrations',
                      value: '${s.n('registrations')}',
                    ),
                    AdmDetail(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Confirmed',
                      value: '${s.n('confirmed')}',
                    ),
                    AdmDetail(
                      icon: Icons.hourglass_empty_rounded,
                      label: 'Pending',
                      value: '${s.n('pending')}',
                    ),
                    AdmDetail(
                      icon: Icons.payments_rounded,
                      label: 'Collected',
                      value: '${s.currency} ${s.collected.toStringAsFixed(0)}'
                          .trim(),
                    ),
                    AdmDetail(
                      icon: Icons.workspace_premium_rounded,
                      label: 'Certificates',
                      value: '${s.n('certificates')}',
                    ),
                  ],
                ),
                const AdmHeading('Details'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.groups_rounded,
                      label: 'For',
                      value: _or(r.audienceLabel),
                    ),
                    AdmDetail(
                      icon: Icons.event_rounded,
                      label: 'Window',
                      value: _or(r.window),
                    ),
                    AdmDetail(
                      icon: Icons.event_available_rounded,
                      label: 'Registration',
                      value: _or(d.text('registration_window')),
                    ),
                    AdmDetail(
                      icon: Icons.school_rounded,
                      label: 'Academic year',
                      value: _or(d.text('academic_year')),
                    ),
                    AdmDetail(
                      icon: Icons.business_rounded,
                      label: 'Organised by',
                      value: _or(d.text('organised_by')),
                    ),
                  ],
                ),
                if (d.text('short_description').isNotEmpty) ...[
                  const AdmHeading('About'),
                  AdmPanel(
                    padding: const EdgeInsets.all(14),
                    children: [
                      Text(d.text('short_description'), style: AdmText.body()),
                    ],
                  ),
                ],
                if (d.names('categories').isNotEmpty) ...[
                  const AdmHeading('Categories'),
                  AdmPanel(
                    padding: const EdgeInsets.all(14),
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final n in d.names('categories')) AdmBadge(n),
                        ],
                      ),
                    ],
                  ),
                ],
                if (d.names('levels').isNotEmpty) ...[
                  const AdmHeading('Levels'),
                  AdmPanel(
                    padding: const EdgeInsets.all(14),
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final n in d.names('levels')) AdmBadge(n),
                        ],
                      ),
                    ],
                  ),
                ],
                if (d.fees.isNotEmpty) ...[
                  const AdmHeading('Fees'),
                  AdmPanel(
                    divided: true,
                    children: [
                      for (final f in d.fees)
                        AdmDetail(
                          icon: Icons.sell_rounded,
                          label: [
                            asStrOf(f['country']),
                            asStrOf(f['board']),
                          ].where((v) => v.isNotEmpty).join(' · '),
                          value:
                              '${asStrOf(f['currency'])} ${asStrOf(f['amount'])}'
                                  .trim(),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String asStrOf(Object? v) => v == null ? '' : '$v';
