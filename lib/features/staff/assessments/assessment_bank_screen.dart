import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessments_data.dart';
import '../../../core/util/plural.dart';

/// The question bank for one assessment: published questions of its subject
/// (in its chapters when it has some) that are not in it yet. Tick several,
/// then Add. Pops true when something was added.
class AssessmentBankScreen extends ConsumerStatefulWidget {
  const AssessmentBankScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<AssessmentBankScreen> createState() => _BankState();
}

class _BankState extends ConsumerState<AssessmentBankScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  int? _chapterId;
  final _box = TextEditingController();
  final _picked = <int>{};
  Timer? _typing;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) => ref
          .read(assessmentsRepoProvider)
          .bank(widget.id, _search, _chapterId, page),
    )..reset();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _paged.dispose();
    _box.dispose();
    super.dispose();
  }

  void _apply(String v) {
    _typing?.cancel();
    setState(() => _search = v);
    _paged.reset();
  }

  void _typed(String v) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 450), () {
      if (mounted && v.trim() != _search) _apply(v.trim());
    });
  }

  Future<void> _pickChapter() async {
    final manage = await ref.read(assessmentManageProvider(widget.id).future);
    if (!mounted) return;
    final chosen = {
      for (final i in (manage.assessment['chapter_ids'] as List? ?? const []))
        ?asInt(i),
    };
    // The bank already follows the chapters of the assessment; this narrows it.
    final chapters = [
      for (final c in manage.chapters)
        if (chosen.isEmpty || chosen.contains(asInt(c['id']))) c,
    ];
    final v = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text('Chapter', style: AdmText.title())),
              ListTile(
                title: const Text('All chapters'),
                trailing: _chapterId == null
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, 0),
              ),
              for (final ch in chapters)
                ListTile(
                  title: Text('${ch['name']}'),
                  trailing: _chapterId == asInt(ch['id'])
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(c, asInt(ch['id'])),
                ),
            ],
          ),
        ),
      ),
    );
    if (v == null || !mounted) return;
    setState(() => _chapterId = v == 0 ? null : v);
    unawaited(_paged.reset());
  }

  Future<void> _attach() async {
    if (_busy || _picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final m = await ref
          .read(assessmentsRepoProvider)
          .attach(widget.id, _picked.toList());
      if (!mounted) return;
      showToast(context, m);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      bottomNavigationBar: AdmBottomBar(
        note: _picked.isEmpty ? 'Tick the questions to add.' : null,
        child: AdmButton(
          label: _picked.isEmpty
              ? 'Add questions'
              : 'Add ${_picked.length} question${_picked.length == 1 ? '' : 's'}',
          busy: _busy,
          onPressed: _picked.isEmpty ? null : _attach,
        ),
      ),
      body: Column(
        children: [
          AdmHero(
            title: 'Question bank',
            subtitle: _paged.items.isEmpty && _paged.extra.isEmpty
                ? 'Loading…'
                : '${asInt(_paged.extra['total']) ?? 0} available',
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                controller: _box,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                onSubmitted: (v) => _apply(v.trim()),
                style: AdmText.body(),
                decoration: InputDecoration(
                  hintText: 'Search code or text',
                  fillColor: Colors.white,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: Adm.muted,
                  ),
                  suffixIcon: _box.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Adm.muted,
                          ),
                          onPressed: () {
                            _box.clear();
                            _apply('');
                          },
                        ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: ActionChip(
                avatar: const Icon(Icons.menu_book_rounded, size: 18),
                label: Text(_chapterId == null ? 'Chapter' : 'Chapter chosen'),
                onPressed: _pickChapter,
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: RefreshIndicator(
                onRefresh: _paged.reset,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No questions to add',
                      emptyBody:
                          'Only published questions of this subject that are not in the assessment are listed.',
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

  Widget _row(Map<String, dynamic> q) {
    final id = asInt(q['id']) ?? 0;
    final on = _picked.contains(id);
    return AdmPanel(
      padding: const EdgeInsets.fromLTRB(4, 8, 14, 8),
      children: [
        InkWell(
          onTap: () =>
              setState(() => on ? _picked.remove(id) : _picked.add(id)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: on,
                onChanged: (v) => setState(
                  () => v == true ? _picked.add(id) : _picked.remove(id),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${q['code']}', style: AdmText.title()),
                      const SizedBox(height: 4),
                      Text('${q['text']}', style: AdmText.body()),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          AdmBadge(plural(q['marks'], 'mark')),
                          if ((asStr(q['type']) ?? '').isNotEmpty)
                            AdmBadge('${q['type']}'),
                          if ((asStr(q['chapter']) ?? '').isNotEmpty)
                            AdmBadge('${q['chapter']}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
