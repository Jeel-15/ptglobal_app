import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/paged.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessment_bank_screen.dart';
import 'assessments_data.dart';
import '../../../core/util/plural.dart';

/// The questions in one assessment, in order. A role that may edit sets each
/// question's marks (empty = the question's own marks) and removes questions;
/// a role that may add opens the question bank to add more.
class AssessmentQuestionsScreen extends ConsumerStatefulWidget {
  const AssessmentQuestionsScreen({
    super.key,
    required this.id,
    required this.title,
  });
  final int id;
  final String title;

  @override
  ConsumerState<AssessmentQuestionsScreen> createState() => _QuestionsState();
}

class _QuestionsState extends ConsumerState<AssessmentQuestionsScreen> {
  late final Paged<Map<String, dynamic>> _paged;
  String _search = '';
  final _box = TextEditingController();
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _paged = Paged<Map<String, dynamic>>(
      (page) =>
          ref.read(assessmentsRepoProvider).questions(widget.id, _search, page),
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

  AssessmentCan get _can =>
      _paged.extra['can'] as AssessmentCan? ?? const AssessmentCan();

  Future<void> _add() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AssessmentBankScreen(id: widget.id)),
    );
    if (done == true && mounted) unawaited(_paged.reset());
  }

  Future<void> _marks(Map<String, dynamic> q) async {
    final field = TextEditingController(
      text: q['marks_override'] == null ? '' : '${q['marks_override']}',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Marks for ${q['code']}'),
        content: AdmInput(
          label: 'Marks (empty = ${q['default_marks']})',
          controller: field,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, field.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    final value = result.isEmpty ? null : double.tryParse(result);
    if (result.isNotEmpty && (value == null || value < 0 || value > 1000)) {
      showToast(context, 'Marks must be from 0 to 1000.', error: true);
      return;
    }
    await _call(
      () => ref
          .read(assessmentsRepoProvider)
          .setMarks(widget.id, asInt(q['question_id']) ?? 0, value),
    );
  }

  Future<void> _remove(Map<String, dynamic> q) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this question?'),
        content: Text(
          '${q['code']} leaves this assessment. It stays in the bank.',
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
    if (ok != true || !mounted) return;
    await _call(
      () => ref
          .read(assessmentsRepoProvider)
          .detach(widget.id, asInt(q['question_id']) ?? 0),
    );
  }

  Future<void> _call(Future<String> Function() action) async {
    try {
      final m = await action();
      if (!mounted) return;
      showToast(context, m);
      unawaited(_paged.reset());
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _paged,
    builder: (context, _) => Scaffold(
      body: Column(
        children: [
          AdmHero(
            title: 'Questions',
            subtitle: widget.title,
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            actions: [
              // The website lets adding questions follow assessment.add.
              if (_can.add)
                IconButton(
                  tooltip: 'Add questions from the bank',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: _add,
                ),
            ],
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
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      sliver: SliverList.separated(
                        itemCount: _paged.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) => _row(_paged.items[i]),
                      ),
                    ),
                    PagedFooter(
                      paged: _paged,
                      emptyTitle: 'No questions yet',
                      emptyBody: _search.isEmpty
                          ? 'Add questions from the bank.'
                          : 'No question matches this search.',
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
    final overridden = q['marks_override'] != null;
    return AdmPanel(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${q['order']}. ${q['code']}', style: AdmText.title()),
                  const SizedBox(height: 4),
                  Text('${q['text']}', style: AdmText.body()),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      AdmBadge(
                        plural(q['marks'], 'mark'),
                        tone: overridden ? AdmTone.info : AdmTone.neutral,
                      ),
                      if ((asStr(q['type']) ?? '').isNotEmpty)
                        AdmBadge('${q['type']}'),
                      if ((asStr(q['chapter']) ?? '').isNotEmpty)
                        AdmBadge('${q['chapter']}'),
                    ],
                  ),
                ],
              ),
            ),
            if (_can.edit) ...[
              IconButton(
                tooltip: 'Set marks',
                icon: const Icon(Icons.edit_note_rounded),
                onPressed: () => _marks(q),
              ),
              IconButton(
                tooltip: 'Remove question',
                icon: const Icon(Icons.delete_outline_rounded),
                color: Adm.bad,
                onPressed: () => _remove(q),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
