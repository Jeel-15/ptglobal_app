import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_bank_filter.dart';
import 'contests_data.dart';
import '../../../core/util/plural.dart';

/// The Questions page of a quiz contest: pick a level, see its settings and
/// questions, add from the question bank and remove, as on the website.
class ContestQuestionsScreen extends ConsumerStatefulWidget {
  const ContestQuestionsScreen({
    super.key,
    required this.id,
    required this.name,
  });
  final int id;
  final String name;

  @override
  ConsumerState<ContestQuestionsScreen> createState() => _QState();
}

class _QState extends ConsumerState<ContestQuestionsScreen> {
  int _level = 0;
  bool _busy = false;

  void _reload() {
    ref.invalidate(contestQuestionsProvider(widget.id));
    ref.invalidate(contestAttachedProvider);
  }

  Future<void> _remove(Map<String, dynamic> q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this question?'),
        content: Text(
          '${asStr(q['code']) ?? 'Question'} will be taken off this level. It stays in the question bank.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final m = await ref
          .read(contestsRepoProvider)
          .detachQuestion(widget.id, asInt(q['id']) ?? 0);
      if (!mounted) return;
      showToast(context, m);
      _reload();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _show(Map<String, dynamic> q) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _QuestionSheet(
      id: widget.id,
      questionId: asInt(q['question_id']) ?? asInt(q['id']) ?? 0,
    ),
  );

  Future<void> _settings(
    Map<String, dynamic> level,
    Map<String, dynamic> caps,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _SettingsSheet(contestId: widget.id, level: level, caps: caps),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _add(int level) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _BankScreen(id: widget.id, level: level),
      ),
    );
    if (done == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contestQuestionsProvider(widget.id));
    return Scaffold(
      body: Column(
        children: [
          AdmHero(title: 'Questions', subtitle: widget.name),
          Expanded(
            child: AsyncView<Map<String, dynamic>>(
              value: async,
              errorText: 'Could not load the questions.',
              loading: const Padding(
                padding: EdgeInsets.all(16),
                child: AdmLoading(),
              ),
              onRetry: _reload,
              data: _body,
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final levels = asMapList(d['levels']);
    final can = asMap(d['can']);
    final canAdd = asBool(can['add']);
    final canEdit = asBool(can['edit']);
    if (levels.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('This contest has no quiz levels yet.'),
        ),
      );
    }
    final i = _level.clamp(0, levels.length - 1);
    final level = levels[i];
    final lid = asInt(level['id']) ?? 0;
    final attached = ref.watch(contestAttachedProvider((widget.id, lid)));
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await ref.read(contestQuestionsProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          AdmTabs(
            tabs: [
              for (final l in levels)
                (
                  '${l['id']}',
                  asStr(l['name']) ?? 'Level',
                  asInt(l['questions']) ?? 0,
                  AdmTone.neutral,
                ),
            ],
            selected: i,
            onPick: (v) => setState(() => _level = v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdmHeading('Level settings'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.timer_rounded,
                      label: 'Time',
                      value: '${asInt(level['duration_minutes']) ?? 0} minutes',
                    ),
                    AdmDetail(
                      icon: Icons.replay_rounded,
                      label: 'Attempts allowed',
                      value: '${asInt(level['max_attempts']) ?? 1}',
                    ),
                    AdmDetail(
                      icon: Icons.shuffle_rounded,
                      label: 'Shuffle questions',
                      value: asBool(level['shuffle_questions']) ? 'Yes' : 'No',
                    ),
                    AdmDetail(
                      icon: Icons.check_circle_outline_rounded,
                      label: 'Pass mark',
                      value:
                          '${asStr(level['pass_percent']) ?? level['pass_percent']}%',
                    ),
                    if ((asStr(level['instructions']) ?? '').isNotEmpty)
                      AdmDetail(
                        icon: Icons.notes_rounded,
                        label: 'Instructions',
                        value: asStr(level['instructions'])!,
                      ),
                  ],
                ),
                if (canEdit) ...[
                  const SizedBox(height: 10),
                  AdmButton(
                    label: 'Edit level settings',
                    onPressed: () => _settings(level, asMap(d['caps'])),
                  ),
                ],
                AdmHeading('Questions (${asInt(level['questions']) ?? 0})'),
                if (canAdd) ...[
                  AdmButton(
                    label: 'Add from question bank',
                    onPressed: () => _add(lid),
                  ),
                  const SizedBox(height: 12),
                ],
                AsyncView<List<Map<String, dynamic>>>(
                  value: attached,
                  errorText: 'Could not load this level.',
                  loading: const AdmLoading(),
                  onRetry: () => ref.invalidate(contestAttachedProvider),
                  data: (rows) => rows.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text('No questions in this level yet.'),
                          ),
                        )
                      : AdmPanel(
                          divided: true,
                          children: [
                            for (final q in rows)
                              AdmRow(
                                icon: Icons.help_outline_rounded,
                                title: asStr(q['title']) ?? '—',
                                subtitle:
                                    [
                                          asStr(q['code']),
                                          asStr(q['type']),
                                          asStr(q['subject']),
                                          '${asStr(q['effective_marks']) ?? q['effective_marks']} marks',
                                        ]
                                        .where(
                                          (v) =>
                                              (v ?? '').isNotEmpty && v != '—',
                                        )
                                        .join(' · '),
                                onTap: () => _show(q),
                                trailing: canEdit
                                    ? IconButton(
                                        tooltip: 'Remove question',
                                        icon: const Icon(
                                          Icons.remove_circle_outline_rounded,
                                          color: Adm.bad,
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _remove(q),
                                      )
                                    : null,
                              ),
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
}

/// One attached question with its options, read only.
class _QuestionSheet extends ConsumerWidget {
  const _QuestionSheet({required this.id, required this.questionId});
  final int id;
  final int questionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = contestQuestionProvider((id, questionId));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: AsyncView<Map<String, dynamic>>(
          value: ref.watch(f),
          errorText: 'Could not load this question.',
          loading: const Padding(
            padding: EdgeInsets.all(24),
            child: AdmLoading(),
          ),
          onRetry: () => ref.invalidate(f),
          data: (q) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${asStr(q['code']) ?? ''} · ${asStr(q['type_label']) ?? ''}',
                style: AdmText.small(),
              ),
              const SizedBox(height: 8),
              Text(_plain(asStr(q['statement'])), style: AdmText.body()),
              const SizedBox(height: 12),
              for (final o in asMapList(q['options']))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        asBool(o['is_correct'])
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: asBool(o['is_correct']) ? Adm.ok : Adm.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _plain(asStr(o['option_text'])).isEmpty
                              ? '(image)'
                              : _plain(asStr(o['option_text'])),
                          style: AdmText.body(),
                        ),
                      ),
                    ],
                  ),
                ),
              if ((asStr(q['explanation']) ?? '').isNotEmpty) ...[
                const AdmHeading('Explanation'),
                Text(_plain(asStr(q['explanation'])), style: AdmText.body()),
              ],
              const SizedBox(height: 8),
              Text(
                'Marks ${q['marks']} · Negative ${q['negative_marks'] ?? 0}',
                style: AdmText.small(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _plain(String? h) => (h ?? '')
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Time, attempts, shuffle and instructions of one level.
class _SettingsSheet extends ConsumerStatefulWidget {
  const _SettingsSheet({
    required this.contestId,
    required this.level,
    required this.caps,
  });
  final int contestId;
  final Map<String, dynamic> level;
  final Map<String, dynamic> caps;

  @override
  ConsumerState<_SettingsSheet> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<_SettingsSheet> {
  late final _minutes = TextEditingController(
    text: '${asInt(widget.level['duration_minutes']) ?? 20}',
  );
  late final _attempts = TextEditingController(
    text: '${asInt(widget.level['max_attempts']) ?? 1}',
  );
  late final _notes = TextEditingController(
    text: asStr(widget.level['instructions']) ?? '',
  );
  late bool _shuffle = asBool(widget.level['shuffle_questions']);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _minutes.dispose();
    _attempts.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final min = int.tryParse(_minutes.text.trim());
    final att = int.tryParse(_attempts.text.trim());
    final lo = asInt(widget.caps['min_duration_minutes']) ?? 1;
    final hi = asInt(widget.caps['max_duration_minutes']) ?? 300;
    final maxAtt = asInt(widget.caps['max_attempts']) ?? 20;
    if (min == null || min < lo || min > hi) {
      setState(() => _error = 'Time must be between $lo and $hi minutes.');
      return;
    }
    if (att == null || att < 1 || att > maxAtt) {
      setState(() => _error = 'Attempts must be between 1 and $maxAtt.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = await ref
          .read(contestsRepoProvider)
          .saveLevelSettings(widget.contestId, asInt(widget.level['id']) ?? 0, {
            'duration_minutes': min,
            'max_attempts': att,
            'shuffle_questions': _shuffle,
            'instructions': _notes.text.trim(),
          });
      if (!mounted) return;
      showToast(context, m);
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.errors.values.isEmpty
              ? e.friendly
              : e.errors.values.first.first;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              asStr(widget.level['name']) ?? 'Level',
              style: AdmText.title(),
            ),
            const SizedBox(height: 12),
            AdmInput(
              label: 'Time (minutes)',
              controller: _minutes,
              keyboard: TextInputType.number,
              digits: 3,
            ),
            AdmInput(
              label: 'Attempts allowed',
              controller: _attempts,
              keyboard: TextInputType.number,
              digits: 2,
            ),
            AdmInput(label: 'Instructions', controller: _notes, lines: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Shuffle questions', style: AdmText.body()),
              value: _shuffle,
              onChanged: (v) => setState(() => _shuffle = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: AdmText.small(Adm.bad)),
              ),
            AdmButton(label: 'Save', busy: _busy, onPressed: _save),
          ],
        ),
      ),
    ),
  );
}

/// The question bank for one level: search, pick, add.
class _BankScreen extends ConsumerStatefulWidget {
  const _BankScreen({required this.id, required this.level});
  final int id;
  final int level;

  @override
  ConsumerState<_BankScreen> createState() => _BankState();
}

class _BankState extends ConsumerState<_BankScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  final _search = TextEditingController();
  final _picked = <int>{};
  BankFilters _filters = {};
  Timer? _typing;
  String _q = '';
  bool _busy = false;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref.read(contestsRepoProvider).bankQuestions(
        widget.id,
        widget.level,
        _q,
        {for (final e in _filters.entries) e.key: e.value.value},
        page,
      ),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _q) {
        _q = v.trim();
        _paged.reset();
      }
    });
  }

  Future<void> _filter() async {
    final f = await showModalBottomSheet<BankFilters>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BankFilterSheet(contestId: widget.id, current: _filters),
    );
    if (f == null || !mounted) return;
    setState(() => _filters = {...f});
    await _paged.reset();
  }

  Future<void> _attach() async {
    if (_busy || _picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final m = await ref
          .read(contestsRepoProvider)
          .attachQuestions(widget.id, widget.level, _picked.toList());
      if (!mounted) return;
      showToast(context, m);
      _added = true;
      _picked.clear();
      unawaited(_paged.reset());
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) Navigator.of(context).pop(_added);
    },
    child: ListenableBuilder(
      listenable: _paged,
      builder: (context, _) => Scaffold(
        bottomNavigationBar: _picked.isEmpty
            ? null
            : AdmBottomBar(
                child: AdmButton(
                  label: 'Add ${_picked.length} to this level',
                  busy: _busy,
                  onPressed: _attach,
                ),
              ),
        body: Column(
          children: [
            AdmHero(
              title: 'Question bank',
              subtitle: 'Published questions not yet in this level',
              actions: [
                IconButton(
                  tooltip: _filters.isEmpty
                      ? 'Filter'
                      : 'Filter (${_filters.length})',
                  icon: Badge(
                    isLabelVisible: _filters.isNotEmpty,
                    label: Text('${_filters.length}'),
                    child: const Icon(Icons.filter_list_rounded),
                  ),
                  onPressed: _filter,
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  style: AdmText.body(),
                  decoration: const InputDecoration(
                    hintText: 'Search code or question',
                    fillColor: Colors.white,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: Adm.muted,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _paged.reset,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final q = _paged.items[i];
                          final qid = asInt(q['id']) ?? 0;
                          final on = _picked.contains(qid);
                          void flip() => setState(
                            () => on ? _picked.remove(qid) : _picked.add(qid),
                          );
                          return AdmPanel(
                            children: [
                              AdmRow(
                                leading: Checkbox(
                                  value: on,
                                  onChanged: (_) => flip(),
                                ),
                                title: asStr(q['title']) ?? '—',
                                subtitle:
                                    [
                                          asStr(q['code']),
                                          asStr(q['type']),
                                          asStr(q['scope']),
                                          plural(q['marks'], 'mark'),
                                        ]
                                        .where(
                                          (v) =>
                                              (v ?? '').isNotEmpty && v != '—',
                                        )
                                        .join(' · '),
                                showChevron: false,
                                onTap: flip,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No questions',
                      emptyBody: 'No published question is left to add.',
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 40)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
