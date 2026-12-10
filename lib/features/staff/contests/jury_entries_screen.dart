import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/files.dart';
import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';
import 'jury_screen.dart';

/// Every entry of the contest with who judges it and the marks so far. A
/// juror opens the entries given to them; a manager assigns jurors.
class JuryEntriesScreen extends ConsumerStatefulWidget {
  const JuryEntriesScreen({
    super.key,
    required this.id,
    required this.name,
    required this.canManage,
    this.mineOnly = false,
  });
  final int id;
  final String name;
  final bool canManage;

  /// A juror's own view: only the entries given to them, tap to score, no
  /// other juror's name or marks (the website's blind scoring).
  final bool mineOnly;

  @override
  ConsumerState<JuryEntriesScreen> createState() => _EntriesState();
}

class _EntriesState extends ConsumerState<JuryEntriesScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _status = '';
  late bool _mine = widget.mineOnly;

  static const _tabs = [
    ('', 'All'),
    ('pending', 'Not started'),
    ('in_progress', 'Needs score'),
    ('complete', 'Ready'),
    ('drift', 'Needs review'),
  ];

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref
          .read(contestsRepoProvider)
          .juryEntries(widget.id, _status, _mine, page),
    )..reset();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _pool => asMapList(_paged.extra['pool']);

  Future<void> _autoAssign() async {
    if (!await juryAsk(
      context,
      'Assign jurors automatically?',
      'Entries get jurors from the pool until each has enough. Jurors are emailed.',
      'Assign',
    )) {
      return;
    }
    if (!mounted) return;
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).assignJuror(widget.id, {
        'mode': 'auto',
      }),
    );
    if (ok) await _paged.reset();
  }

  Future<void> _open(Map<String, dynamic> e) async {
    final id = asInt(e['id']) ?? 0;
    final jurors = asMapList(e['jurors']);
    final free = _pool
        .where((p) => !jurors.any((j) => j['user_id'] == p['user_id']))
        .toList();
    final pick = await showModalBottomSheet<(String, int)>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text('${e['entry']}', style: AdmText.title()),
              subtitle: Text(
                '${e['scored']} of ${e['need']} scored'
                '${e['avg'] == null ? '' : ' · average ${e['avg']}'}',
              ),
            ),
            if (e['can_score'] == true)
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(
                  e['my_score'] == null
                      ? 'Score this entry'
                      : 'Change my score',
                ),
                onTap: () => Navigator.pop(c, ('score', 0)),
              ),
            if (widget.canManage) ...[
              for (final j in jurors)
                ListTile(
                  leading: const Icon(Icons.person_remove_alt_1_rounded),
                  title: Text('Remove ${j['name']}'),
                  subtitle: j['score'] == null
                      ? null
                      : Text('Scored ${j['score']}'),
                  onTap: () =>
                      Navigator.pop(c, ('remove', asInt(j['user_id']) ?? 0)),
                ),
              for (final p in free)
                ListTile(
                  leading: const Icon(Icons.person_add_alt_1_rounded),
                  title: Text('Assign ${p['name']}'),
                  onTap: () =>
                      Navigator.pop(c, ('add', asInt(p['user_id']) ?? 0)),
                ),
            ],
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    if (pick.$1 == 'score') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => JuryScoreScreen(contest: widget.id, submission: id),
        ),
      );
    } else {
      final remove = pick.$1 == 'remove';
      await juryDo(
        context,
        () => ref.read(contestsRepoProvider).assignJuror(widget.id, {
          'mode': remove ? 'remove' : 'manual',
          'submission_id': id,
          'user_id': pick.$2,
        }),
      );
    }
    if (mounted) await _paged.reset();
  }

  Future<void> _score(Map<String, dynamic> e) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => JuryScoreScreen(
          contest: widget.id,
          submission: asInt(e['id']) ?? 0,
        ),
      ),
    );
    if (!mounted) return;
    ref.invalidate(juryDeskProvider);
    await _paged.reset();
  }

  Widget _mineRow(Map<String, dynamic> e) {
    final mine = e['my_score'];
    final open = e['can_score'] == true;
    return AdmRow(
      icon: Icons.description_rounded,
      title: '${e['entry']}',
      subtitle: mine == null ? 'Not scored yet' : 'You scored $mine',
      trailing: AdmBadge(
        mine == null ? 'To score' : 'Scored',
        tone: mine == null ? AdmTone.info : AdmTone.ok,
      ),
      onTap: open ? () => _score(e) : null,
    );
  }

  Widget _row(Map<String, dynamic> e) {
    if (widget.mineOnly) return _mineRow(e);
    final names = asMapList(e['jurors']).map((j) => '${j['name']}').join(', ');
    return AdmRow(
      icon: Icons.description_rounded,
      title: '${e['entry']}',
      subtitle: [
        names.isEmpty ? 'No juror yet' : names,
        '${e['scored']}/${e['need']} scored',
        if (e['avg'] != null) 'avg ${e['avg']}',
      ].join(' · '),
      trailing: AdmBadge(
        '${e['status_label']}',
        tone: switch (e['status']) {
          'complete' => AdmTone.ok,
          'drift' => AdmTone.bad,
          'in_progress' => AdmTone.info,
          _ => AdmTone.neutral,
        },
      ),
      onTap: (e['can_score'] == true || widget.canManage)
          ? () => _open(e)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: widget.mineOnly ? 'My entries' : 'Entries and scoring',
            subtitle: widget.name,
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            actions: [
              if (widget.canManage)
                IconButton(
                  tooltip: 'Assign jurors automatically',
                  icon: const Icon(Icons.auto_awesome_rounded),
                  onPressed: _autoAssign,
                ),
            ],
            bottom: 8,
          ),
          if (!widget.mineOnly)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('Mine'),
                    selected: _mine,
                    onSelected: (v) {
                      setState(() => _mine = v);
                      _paged.reset();
                    },
                  ),
                  for (final t in _tabs) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(t.$2),
                      selected: _status == t.$1,
                      onSelected: (_) {
                        setState(() => _status = t.$1);
                        _paged.reset();
                      },
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 300) _paged.more();
                return false;
              },
              child: RefreshIndicator(
                onRefresh: _paged.reset,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (_paged.items.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverToBoxAdapter(
                          child: AdmPanel(
                            divided: true,
                            children: [for (final e in _paged.items) _row(e)],
                          ),
                        ),
                      ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: widget.mineOnly
                          ? 'Nothing for you yet'
                          : 'No entries',
                      emptyBody: widget.mineOnly
                          ? 'Entries given to you will show here.'
                          : 'Nothing matches this filter.',
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One entry's score sheet: the file (blind) and marks for each criterion.
class JuryScoreScreen extends ConsumerWidget {
  const JuryScoreScreen({
    super.key,
    required this.contest,
    required this.submission,
  });
  final int contest;
  final int submission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contestScoreSheetProvider((contest, submission)));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Score')) : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: (d) => _Sheet(contest: contest, submission: submission, data: d),
        errorText: 'Could not load this entry.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () =>
            ref.invalidate(contestScoreSheetProvider((contest, submission))),
      ),
    );
  }
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet({
    required this.contest,
    required this.submission,
    required this.data,
  });
  final int contest;
  final int submission;
  final Map<String, dynamic> data;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  late final List<Map<String, dynamic>> _rubric = asMapList(
    widget.data['rubric'],
  );
  late final Map<int, TextEditingController> _marks = {
    for (final r in _rubric)
      asInt(r['id']) ?? 0: TextEditingController(
        text:
            asMapList(widget.data['scores'])
                .where((s) => s['criterion_id'] == r['id'])
                .map((s) => '${s['marks']}')
                .firstOrNull ??
            '',
      ),
  };
  late final _comment = TextEditingController(
    text: asStr(widget.data['comment']) ?? '',
  );
  late bool _veto = widget.data['raise_veto'] == true;
  bool _busy = false;
  bool _dirty = false;
  String? _note;

  @override
  void dispose() {
    for (final c in _marks.values) {
      c.dispose();
    }
    _comment.dispose();
    super.dispose();
  }

  num get _total => _marks.values.fold<num>(
    0,
    (a, c) => a + (num.tryParse(c.text.trim()) ?? 0),
  );

  Future<void> _file() async {
    final f = asMap(widget.data['file']);
    final m = await openApiFile(
      ref,
      '${f['path']}',
      '${widget.data['entry']}.${f['kind'] == 'image' ? 'jpg' : 'pdf'}',
    );
    if (m != null && mounted) showToast(context, m, error: true);
  }

  Future<void> _save() async {
    final scores = <String, num>{};
    for (final r in _rubric) {
      final max = asInt(r['max_marks']) ?? 0;
      final v = num.tryParse(_marks[asInt(r['id']) ?? 0]!.text.trim());
      if (v == null || v < 0 || v > max) {
        setState(
          () => _note = 'Marks for "${r['criteria']}" must be 0 to $max.',
        );
        return;
      }
      scores['${r['id']}'] = v;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    final ok = await juryDo(
      context,
      () => ref.read(contestsRepoProvider).saveScore(
        widget.contest,
        widget.submission,
        {
          'scores': scores,
          'comment': _comment.text.trim(),
          'raise_veto': _veto,
        },
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _dirty = false;
    });
    if (ok) {
      ref.invalidate(
        contestScoreSheetProvider((widget.contest, widget.submission)),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = asMap(widget.data['file']);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) async {
        if (popped) return;
        final nav = Navigator.of(context);
        if (await juryAsk(
          context,
          'Discard changes?',
          'The marks you typed are not saved.',
          'Discard',
        )) {
          nav.pop();
        }
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: 'Submit marks · $_total / ${widget.data['rubric_max']}',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: '${widget.data['entry']}',
              subtitle:
                  'Entry ${widget.data['queue_position']} of ${widget.data['queue_total']}',
              leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              bottom: 14,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  AdmPanel(
                    divided: true,
                    children: [
                      AdmRow(
                        icon: f['kind'] == 'image'
                            ? Icons.image_rounded
                            : Icons.picture_as_pdf_rounded,
                        title: f['has_file'] == true
                            ? 'Open the entry'
                            : 'No file uploaded',
                        subtitle: [
                          '${f['label']}',
                          if (f['pages'] != null) '${f['pages']} pages',
                          '${f['size']}',
                        ].join(' · '),
                        onTap: f['has_file'] == true ? _file : null,
                      ),
                    ],
                  ),
                  const AdmHeading('Marks'),
                  for (final r in _rubric)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AdmPanel(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                        children: [
                          Text('${r['criteria']}', style: AdmText.title()),
                          if ((asStr(r['hint']) ?? '').isNotEmpty)
                            Text('${r['hint']}', style: AdmText.small()),
                          AdmInput(
                            label: 'Marks out of ${r['max_marks']}',
                            controller: _marks[asInt(r['id']) ?? 0]!,
                            keyboard: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {
                              _dirty = true;
                              _note = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  AdmPanel(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    children: [
                      AdmInput(
                        label: 'Comment (optional)',
                        controller: _comment,
                        lines: 3,
                        capitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() => _dirty = true),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Raise a veto', style: AdmText.body()),
                        subtitle: Text(
                          'Flags this entry for a manager (for example copied work).',
                          style: AdmText.small(),
                        ),
                        value: _veto,
                        onChanged: (v) => setState(() {
                          _veto = v;
                          _dirty = true;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
