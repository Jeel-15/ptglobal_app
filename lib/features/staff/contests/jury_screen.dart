import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/files.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';
import 'jury_entries_screen.dart';
import '../../../core/util/plural.dart';

/// Runs one action, shows the answer and says whether it worked.
Future<bool> juryDo(
  BuildContext context,
  Future<String> Function() action,
) async {
  try {
    final m = await action();
    if (context.mounted) showToast(context, m);
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.friendly, error: true);
    return false;
  }
}

Future<bool> juryAsk(
  BuildContext context,
  String title,
  String text,
  String yes,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

/// The Jury tab of an upload contest: how it is judged, who judges, the
/// marking sheet, progress, moderation and the ranked results.
class JuryScreen extends ConsumerStatefulWidget {
  const JuryScreen({super.key, required this.id, required this.name});
  final int id;
  final String name;

  @override
  ConsumerState<JuryScreen> createState() => _JuryState();
}

class _JuryState extends ConsumerState<JuryScreen> {
  Future<void> _go(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) ref.invalidate(contestJuryProvider(widget.id));
  }

  Future<void> _mode(Map<String, dynamic> d) async {
    final modes = asMapList(d['modes']);
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in modes)
              ListTile(
                title: Text('${m['label']}'),
                trailing: m['key'] == d['mode']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${m['key']}'),
              ),
          ],
        ),
      ),
    );
    if (pick == null || pick == d['mode'] || !mounted) return;
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).saveJuryMode(widget.id, pick),
    );
    if (ok && mounted) ref.invalidate(contestJuryProvider(widget.id));
  }

  Future<void> _zip(int cat, String name) async {
    final m = await openApiFile(
      ref,
      '/console/contests/${widget.id}/jury/categories/$cat/zip',
      'entries-$name.zip',
    );
    if (m != null && mounted) showToast(context, m, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contestJuryProvider(widget.id));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Jury')) : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: _body,
        errorText: 'Could not load the jury.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestJuryProvider(widget.id)),
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final can = asMap(d['can']);
    final st = asMap(d['stats']);
    int n(String k) => asInt(st[k]) ?? 0;
    final modeLabel = asMapList(
      d['modes'],
    ).where((m) => m['key'] == d['mode']).map((m) => '${m['label']}').join();
    final manage = can['manage'] == true;
    final online = d['allows_score'] == true;
    final rubric = asMapList(d['rubric']);
    final cats = asMapList(d['categories']);
    final open = n('open_moderation');
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        ref.invalidate(contestJuryProvider(widget.id));
        await ref.read(contestJuryProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(title: 'Jury', subtitle: widget.name, bottom: 18),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdmHeading('Progress'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.collections_rounded,
                      label: 'Entries',
                      value: '${n('entries')}',
                    ),
                    AdmDetail(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Fully scored',
                      value: '${n('fully_scored')}',
                    ),
                    AdmDetail(
                      icon: Icons.timelapse_rounded,
                      label: 'In progress',
                      value: '${n('in_progress')}',
                    ),
                    AdmDetail(
                      icon: Icons.hourglass_empty_rounded,
                      label: 'Not started',
                      value: '${n('pending')}',
                    ),
                    AdmDetail(
                      icon: Icons.percent_rounded,
                      label: 'Done',
                      value: '${n('completion_pct')}%',
                    ),
                  ],
                ),
                const AdmHeading('Judging'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmRow(
                      icon: Icons.tune_rounded,
                      title: 'How entries are judged',
                      subtitle: modeLabel,
                      showChevron: manage,
                      onTap: manage ? () => _mode(d) : null,
                    ),
                    AdmRow(
                      icon: Icons.rule_rounded,
                      title: 'Marking sheet',
                      subtitle:
                          '${rubric.length} criteria · ${d['rubric_max']} marks',
                      onTap: () => _go(
                        JuryRubricScreen(
                          id: widget.id,
                          rows: rubric,
                          canEdit: manage,
                        ),
                      ),
                    ),
                    AdmRow(
                      icon: Icons.groups_rounded,
                      title: 'Jurors',
                      subtitle: '${n('active_jurors')} active',
                      onTap: () =>
                          _go(JuryPoolScreen(id: widget.id, canAdd: manage)),
                    ),
                    if (online)
                      AdmRow(
                        icon: Icons.assignment_ind_rounded,
                        title: 'Entries and scoring',
                        subtitle:
                            '${plural(d['jurors_per_entry'], 'juror')} per entry',
                        onTap: () => _go(
                          JuryEntriesScreen(
                            id: widget.id,
                            name: widget.name,
                            canManage: manage,
                          ),
                        ),
                      ),
                    if (online)
                      AdmRow(
                        icon: Icons.flag_rounded,
                        title: 'Moderation',
                        subtitle: open == 0 ? 'Nothing open' : '$open open',
                        onTap: () => _go(
                          JuryModerationScreen(
                            id: widget.id,
                            canManage: manage,
                            canSuspend: can['suspend'] == true,
                          ),
                        ),
                      ),
                    AdmRow(
                      icon: Icons.leaderboard_rounded,
                      title: 'Ranked results',
                      subtitle: d['results_published'] == true
                          ? 'Published'
                          : 'Not published',
                      onTap: () => _go(
                        JuryResultsScreen(
                          id: widget.id,
                          canPublish: can['publish'] == true,
                        ),
                      ),
                    ),
                  ],
                ),
                if (d['has_zip'] == true &&
                    can['zip'] == true &&
                    cats.isNotEmpty) ...[
                  const AdmHeading('Download entries'),
                  AdmPanel(
                    divided: true,
                    children: [
                      for (final c in cats)
                        AdmRow(
                          icon: Icons.folder_zip_rounded,
                          title: '${c['name']}',
                          subtitle: 'ZIP of all entries',
                          onTap: () =>
                              _zip(asInt(c['id']) ?? 0, '${c['name']}'),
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

/// The marking sheet: what each juror scores and out of how many marks.
class JuryRubricScreen extends ConsumerStatefulWidget {
  const JuryRubricScreen({
    super.key,
    required this.id,
    required this.rows,
    required this.canEdit,
  });
  final int id;
  final List<Map<String, dynamic>> rows;
  final bool canEdit;

  @override
  ConsumerState<JuryRubricScreen> createState() => _RubricState();
}

class _RubricState extends ConsumerState<JuryRubricScreen> {
  late final List<
    (TextEditingController, TextEditingController, TextEditingController)
  >
  _r = [
    for (final r in widget.rows)
      (
        TextEditingController(text: asStr(r['criteria']) ?? ''),
        TextEditingController(text: asStr(r['hint']) ?? ''),
        TextEditingController(text: '${asInt(r['max_marks']) ?? 10}'),
      ),
  ];
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    for (final r in _r) {
      r.$1.dispose();
      r.$2.dispose();
      r.$3.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rows = <Map<String, dynamic>>[];
    for (final r in _r) {
      final name = r.$1.text.trim();
      final max = int.tryParse(r.$3.text.trim()) ?? 0;
      if (name.isEmpty || max < 1) {
        setState(
          () => _note = 'Every row needs a name and marks of 1 or more.',
        );
        return;
      }
      rows.add({'criteria': name, 'hint': r.$2.text.trim(), 'max_marks': max});
    }
    if (rows.isEmpty) {
      setState(() => _note = 'Add at least one criterion.');
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).saveRubric(widget.id, rows),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: widget.canEdit
        ? AdmBottomBar(
            note: _note,
            child: AdmButton(label: 'Save', busy: _busy, onPressed: _save),
          )
        : null,
    body: Column(
      children: [
        AdmHero(
          title: 'Marking sheet',
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          actions: [
            if (widget.canEdit)
              IconButton(
                tooltip: 'Add criterion',
                icon: const Icon(Icons.add_rounded),
                onPressed: () => setState(
                  () => _r.add((
                    TextEditingController(),
                    TextEditingController(),
                    TextEditingController(text: '10'),
                  )),
                ),
              ),
          ],
          bottom: 14,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (var i = 0; i < _r.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AdmPanel(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    children: [
                      AdmInput(
                        label: 'Criterion',
                        controller: _r[i].$1,
                        capitalization: TextCapitalization.sentences,
                        enabled: widget.canEdit,
                      ),
                      AdmInput(
                        label: 'Hint (optional)',
                        controller: _r[i].$2,
                        enabled: widget.canEdit,
                      ),
                      AdmInput(
                        label: 'Marks',
                        controller: _r[i].$3,
                        keyboard: TextInputType.number,
                        digits: 3,
                        enabled: widget.canEdit,
                      ),
                      if (widget.canEdit && _r.length > 1)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              final r = _r.removeAt(i);
                              r.$1.dispose();
                              r.$2.dispose();
                              r.$3.dispose();
                            }),
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('Remove'),
                            style: TextButton.styleFrom(
                              foregroundColor: Adm.bad,
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 8),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The jurors of this contest; a manager can add one.
class JuryPoolScreen extends ConsumerWidget {
  const JuryPoolScreen({super.key, required this.id, required this.canAdd});
  final int id;
  final bool canAdd;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: 'Add a juror',
        search: true,
        load: (q) async => [
          for (final j
              in await ref.read(contestsRepoProvider).eligibleJurors(id, q))
            Opt(asInt(j['id']) ?? 0, asStr(j['text']) ?? ''),
        ],
      ),
    );
    if (o == null || !context.mounted) return;
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).addJuror(id, o.id),
    );
    if (ok) ref.invalidate(contestJuryPoolProvider(id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contestJuryPoolProvider(id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jurors'),
        actions: [
          if (canAdd)
            IconButton(
              tooltip: 'Add juror',
              icon: const Icon(Icons.person_add_alt_1_rounded),
              onPressed: () => _add(context, ref),
            ),
        ],
      ),
      body: AsyncView<List<Map<String, dynamic>>>(
        value: async,
        data: (rows) => rows.isEmpty
            ? const Center(child: Text('No jurors added yet.'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AdmPanel(
                    divided: true,
                    children: [
                      for (final m in rows)
                        AdmRow(
                          icon: Icons.person_rounded,
                          title: '${m['name']}',
                          subtitle: asStr(m['email']),
                          trailing: AdmBadge.of(
                            '${m['status']}'.replaceFirstMapped(
                              RegExp('^.'),
                              (x) => x[0]!.toUpperCase(),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
        errorText: 'Could not load the jurors.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestJuryPoolProvider(id)),
      ),
    );
  }
}

/// Entries flagged by a juror's veto or by scores that disagree.
class JuryModerationScreen extends ConsumerWidget {
  const JuryModerationScreen({
    super.key,
    required this.id,
    required this.canManage,
    required this.canSuspend,
  });
  final int id;
  final bool canManage;
  final bool canSuspend;

  Future<void> _resolve(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> i,
    String action,
  ) async {
    final reject = action == 'reject';
    if (!await juryAsk(
      context,
      reject ? 'Reject this entry?' : 'Resolve this flag?',
      reject
          ? 'The entry is rejected and the student is told.'
          : 'The entry stays in the contest.',
      reject ? 'Reject' : 'Resolve',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await juryDo(
      context,
      () => ref
          .read(contestsRepoProvider)
          .resolveModeration(id, asInt(i['id']) ?? 0, action),
    );
    if (ok) ref.invalidate(contestJuryModerationProvider(id));
  }

  Future<void> _suspend(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> i,
  ) async {
    final lift = i['suspended'] == true;
    final reason = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(lift ? 'Lift the suspension?' : 'Suspend this student?'),
        content: lift
            ? Text('${i['student']} can enter contests again.')
            : TextField(
                controller: reason,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(lift ? 'Lift' : 'Suspend'),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (go != true || !context.mounted) return;
    final ok = await juryDo(
      context,
      () => ref
          .read(contestsRepoProvider)
          .suspendStudent(id, asInt(i['student_id']) ?? 0, !lift, text),
    );
    if (ok) ref.invalidate(contestJuryModerationProvider(id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contestJuryModerationProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('Moderation')),
      body: AsyncView<List<Map<String, dynamic>>>(
        value: async,
        data: (rows) => rows.isEmpty
            ? const Center(child: Text('Nothing to moderate.'))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final i in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AdmPanel(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${i['entry']}',
                                  style: AdmText.title(),
                                ),
                              ),
                              AdmBadge('${i['reason']}', tone: AdmTone.warn),
                            ],
                          ),
                          if (asStr(i['student']) != null)
                            Text(
                              '${i['student']} · ${i['campus']}',
                              style: AdmText.small(),
                            ),
                          if ((asStr(i['detail']) ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '${i['detail']}',
                                style: AdmText.body(),
                              ),
                            ),
                          if (canManage || canSuspend)
                            Wrap(
                              spacing: 8,
                              children: [
                                if (canManage) ...[
                                  TextButton(
                                    onPressed: () =>
                                        _resolve(context, ref, i, 'accept'),
                                    child: const Text('Resolve'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _resolve(context, ref, i, 'reject'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Adm.bad,
                                    ),
                                    child: const Text('Reject entry'),
                                  ),
                                ],
                                if (canSuspend && i['student_id'] != null)
                                  TextButton(
                                    onPressed: () => _suspend(context, ref, i),
                                    child: Text(
                                      i['suspended'] == true
                                          ? 'Lift suspension'
                                          : 'Suspend student',
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                ],
              ),
        errorText: 'Could not load moderation.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestJuryModerationProvider(id)),
      ),
    );
  }
}

/// Entries ranked by their average marks, with Publish for a role that may.
class JuryResultsScreen extends ConsumerWidget {
  const JuryResultsScreen({
    super.key,
    required this.id,
    required this.canPublish,
  });
  final int id;
  final bool canPublish;

  Future<void> _publish(BuildContext context, WidgetRef ref) async {
    if (!await juryAsk(
      context,
      'Publish the results?',
      'Winners are announced, certificates are issued and students are emailed. This cannot be undone.',
      'Publish',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).publishJury(id),
    );
    if (ok) {
      ref.invalidate(contestJuryResultsProvider(id));
      ref.invalidate(contestJuryProvider(id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contestJuryResultsProvider(id));
    final published = async.value?['published'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Ranked results')),
      bottomNavigationBar: canPublish && async.hasValue && !published
          ? AdmBottomBar(
              child: AdmButton(
                label: 'Publish results',
                onPressed: () => _publish(context, ref),
              ),
            )
          : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: (d) {
          final rows = asMapList(d['results']);
          if (rows.isEmpty) return const Center(child: Text('No entries yet.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (d['published'] == true)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: AdmBadge('Results published', tone: AdmTone.ok),
                ),
              AdmPanel(
                divided: true,
                children: [
                  for (final r in rows)
                    AdmRow(
                      leading: Text('#${r['rank']}', style: AdmText.title()),
                      title: asStr(r['student']) ?? '${r['entry']}',
                      subtitle: [
                        if (asStr(r['student']) != null) '${r['entry']}',
                        if (asStr(r['campus']) != null) '${r['campus']}',
                        r['avg'] == null ? 'No score yet' : '${r['avg']} marks',
                      ].join(' · '),
                      trailing: AdmBadge(
                        '${r['status_label']}',
                        tone: switch (r['tone']) {
                          'ok' => AdmTone.ok,
                          'warn' => AdmTone.warn,
                          'bad' => AdmTone.bad,
                          _ => AdmTone.neutral,
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
        errorText: 'Could not load the results.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestJuryResultsProvider(id)),
      ),
    );
  }
}
