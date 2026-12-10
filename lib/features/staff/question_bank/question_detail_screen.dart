import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../contests/contest_form_extras.dart' show plainFromHtml;
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'question_bank_data.dart';
import 'question_form_screen.dart';
import '../../../core/util/plural.dart';

/// One question as the website shows it: the statement, the answer, where it
/// belongs, its marks and how students did on it.
class QuestionDetailScreen extends ConsumerStatefulWidget {
  const QuestionDetailScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<QuestionDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<QuestionDetailScreen> {
  Map<String, dynamic>? _stats;
  bool _busy = false;

  Future<void> _analytics() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final d = await ref.read(questionBankRepoProvider).analytics(widget.id);
      if (mounted) setState(() => _stats = asMap(d['data']));
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => QuestionFormScreen(id: widget.id)),
    );
    if (mounted) ref.invalidate(questionDetailProvider(widget.id));
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this question?'),
        content: const Text(
          'It is removed from the bank. Contests that use it keep their results.',
        ),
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
    try {
      final m = await ref.read(questionBankRepoProvider).delete(widget.id);
      if (!mounted) return;
      showToast(context, m);
      nav.pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(questionDetailProvider(widget.id));
    return Scaffold(
      appBar: async.value == null
          ? AppBar(title: const Text('Question'))
          : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: _body,
        errorText: 'Could not load this question.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(questionDetailProvider(widget.id)),
      ),
    );
  }

  AdmTone _tone(String s) => switch (s) {
    'published' => AdmTone.ok,
    'approved' => AdmTone.info,
    'review' => AdmTone.warn,
    _ => AdmTone.neutral,
  };

  Widget _body(Map<String, dynamic> d) {
    final q = asMap(d['question']);
    final names = asMap(d['names']);
    final can = QuestionCan.fromJson(asMap(d['can']));
    final status = asStr(q['publish_status']) ?? 'draft';
    final detail = <(String, String)>[
      for (final e in const [
        ('board', 'Board'),
        ('grade', 'Class'),
        ('subject', 'Subject'),
        ('chapter', 'Chapter'),
        ('topic', 'Topic'),
        ('sub_topic', 'Sub-topic'),
        ('medium', 'Medium'),
        ('university', 'University'),
        ('degree_level', 'Degree level'),
        ('degree', 'Degree'),
        ('major', 'Major'),
        ('semester', 'Semester'),
        ('bloom_level', 'Bloom level'),
        ('difficulty_band', 'Difficulty'),
      ])
        if ((asStr(names[e.$1]) ?? '').isNotEmpty) (e.$2, '${names[e.$1]}'),
      if (asStr(q['cognitive_skill']) != null)
        ('Skill', '${q['cognitive_skill']}'.replaceAll('_', ' ')),
      ('Marks', '${q['marks']}'),
      if ((num.tryParse('${q['negative_marks']}') ?? 0) > 0)
        ('Negative marks', '${q['negative_marks']}'),
      if (q['passing_marks'] != null)
        ('Passing marks', '${q['passing_marks']}'),
      if (q['time_seconds'] != null) ('Time', '${q['time_seconds']} s'),
      (
        'Added',
        (asStr(q['entry_source']) ?? 'manual') == 'csv'
            ? 'CSV import'
            : 'By hand',
      ),
    ];
    final explanation = plainFromHtml(asStr(q['explanation']));
    final hint = asStr(q['hint_text']) ?? '';
    final video = asStr(q['video_solution_url']) ?? '';
    final translations = asMapList(q['translations']);
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        ref.invalidate(questionDetailProvider(widget.id));
        await ref.read(questionDetailProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(
            title: asStr(q['code']) ?? 'Question',
            subtitle: asStr(d['type_label']),
            bottom: 18,
            actions: [
              if (can.edit)
                IconButton(
                  tooltip: 'Edit question',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: _edit,
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  AdmBadge('${d['status_label']}', tone: _tone(status)),
                  AdmBadge('${d['track_label']}'),
                  AdmBadge(plural(q['marks'], 'mark')),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdmHeading('Question'),
                AdmPanel(
                  padding: const EdgeInsets.all(14),
                  children: [
                    if ((asStr(q['title']) ?? '').isNotEmpty)
                      Text('${q['title']}', style: AdmText.title()),
                    Text(
                      plainFromHtml(asStr(q['statement'])),
                      style: AdmText.body(),
                    ),
                  ],
                ),
                ..._answer(q),
                const AdmHeading('Details'),
                AdmPanel(
                  divided: true,
                  children: [
                    for (final r in detail)
                      AdmDetail(
                        icon: Icons.label_outline_rounded,
                        label: r.$1,
                        value: r.$2,
                      ),
                  ],
                ),
                if (explanation.isNotEmpty ||
                    hint.isNotEmpty ||
                    video.isNotEmpty) ...[
                  const AdmHeading('Help for students'),
                  AdmPanel(
                    divided: true,
                    children: [
                      if (explanation.isNotEmpty)
                        AdmDetail(
                          icon: Icons.lightbulb_outline_rounded,
                          label: 'Explanation',
                          value: explanation,
                        ),
                      if (hint.isNotEmpty)
                        AdmDetail(
                          icon: Icons.tips_and_updates_outlined,
                          label: 'Hint',
                          value: hint,
                        ),
                      if (video.isNotEmpty)
                        AdmDetail(
                          icon: Icons.ondemand_video_rounded,
                          label: 'Video solution',
                          value: video,
                        ),
                    ],
                  ),
                ],
                if (translations.isNotEmpty) ...[
                  const AdmHeading('Other languages'),
                  AdmPanel(
                    divided: true,
                    children: [
                      for (final t in translations)
                        AdmDetail(
                          icon: Icons.translate_rounded,
                          label: '${t['language']}',
                          value: plainFromHtml(asStr(t['statement'])),
                        ),
                    ],
                  ),
                ],
                const AdmHeading('How students did'),
                AdmPanel(
                  divided: true,
                  children: [
                    if (_stats == null)
                      AdmRow(
                        icon: Icons.bar_chart_rounded,
                        title: 'Show analytics',
                        subtitle:
                            'Refreshes the numbers from all answers so far',
                        trailing: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : null,
                        onTap: _analytics,
                      )
                    else
                      ..._statsRows(_stats!),
                  ],
                ),
                if (can.delete) ...[
                  const SizedBox(height: 20),
                  AdmButton(
                    label: 'Delete question',
                    icon: Icons.delete_outline_rounded,
                    onPressed: _delete,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _statsRows(Map<String, dynamic> s) {
    Widget row(IconData i, String l, String k) =>
        AdmDetail(icon: i, label: l, value: '${s[k] ?? '—'}');
    return [
      row(Icons.groups_rounded, 'Answers', 'responses'),
      row(
        Icons.check_circle_outline_rounded,
        'Got it right',
        'correct_answer_rate',
      ),
      row(Icons.skip_next_rounded, 'Skipped', 'skip_rate'),
      row(Icons.timer_outlined, 'Average time', 'avg_time'),
      row(Icons.speed_rounded, 'Facility index', 'facility_index'),
      row(
        Icons.compare_arrows_rounded,
        'Discrimination',
        'discrimination_index',
      ),
      row(Icons.error_outline_rounded, 'Most chosen wrong answer', 'top_wrong'),
      if (s['review'] == true)
        AdmDetail(
          icon: Icons.flag_rounded,
          label: 'Needs a review',
          value: asStr(s['review_reason']) ?? 'Flagged',
        ),
    ];
  }

  /// The answer part, by what the question type keeps.
  List<Widget> _answer(Map<String, dynamic> q) {
    final options = asMapList(q['options']);
    final blanks = asMapList(q['blanks']);
    final pairs = asMapList(q['match_pairs']);
    final order = asMapList(q['order_items']);
    final rubrics = asMapList(q['rubrics']);
    final model = asStr(q['model_answer']) ?? '';
    final media = asMap(q['media']);
    final children = <Widget>[
      for (final o in options)
        AdmRow(
          icon: o['is_correct'] == true
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          title: (asStr(o['option_text']) ?? '').isEmpty
              ? 'Image option'
              : plainFromHtml(asStr(o['option_text'])),
          subtitle: o['is_correct'] == true ? 'Correct answer' : null,
          showChevron: false,
        ),
      for (final b in blanks)
        AdmDetail(
          icon: Icons.edit_rounded,
          label: 'Blank ${b['position']}',
          value: '${b['correct_value']}',
        ),
      for (final p in pairs)
        AdmDetail(
          icon: Icons.link_rounded,
          label: '${p['left_text']}',
          value: '${p['right_text']}',
        ),
      for (var i = 0; i < order.length; i++)
        AdmDetail(
          icon: Icons.format_list_numbered_rounded,
          label: 'Step ${i + 1}',
          value: '${order[i]['item_text']}',
        ),
      if (q['numeric_answer'] != null)
        AdmDetail(
          icon: Icons.pin_rounded,
          label: 'Correct number',
          value:
              '${q['numeric_answer']}${q['numeric_tolerance'] != null ? ' (± ${q['numeric_tolerance']})' : ''}',
        ),
      if (model.isNotEmpty)
        AdmDetail(
          icon: Icons.notes_rounded,
          label: 'Model answer',
          value: model,
        ),
      for (final r in rubrics)
        AdmDetail(
          icon: Icons.rule_rounded,
          label: '${r['criteria']}',
          value: '${r['max_marks']} marks',
        ),
      if (media.isNotEmpty)
        AdmDetail(
          icon: Icons.perm_media_rounded,
          label: 'Media',
          value:
              asStr(media['original_name']) ??
              asStr(media['url']) ??
              'Attached',
        ),
    ];
    if (children.isEmpty) return const [];
    return [
      const AdmHeading('Answer'),
      AdmPanel(divided: true, children: children),
    ];
  }
}
