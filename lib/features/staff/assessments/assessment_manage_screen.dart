import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessment_form_screen.dart';
import 'assessment_questions_screen.dart';
import 'assessments_data.dart';
import '../../../core/util/plural.dart';

/// The website's Manage page of one assessment: publish, chapters, questions
/// and reading materials. Every button follows the permission, with the
/// website's own pairing (adding questions and materials needs assessment.add).
class AssessmentManageScreen extends ConsumerStatefulWidget {
  const AssessmentManageScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<AssessmentManageScreen> createState() => _ManageState();
}

class _ManageState extends ConsumerState<AssessmentManageScreen> {
  bool _busy = false;

  void _reload() => ref.invalidate(assessmentManageProvider(widget.id));

  /// Runs one change on the server; shows the website's message either way.
  Future<bool> _run(Future<String> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      final m = await action();
      if (!mounted) return false;
      showToast(context, m);
      _reload();
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        showToast(
          context,
          e.errors.values.isEmpty ? e.friendly : e.errors.values.first.first,
          error: true,
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push<int?>(
      MaterialPageRoute(builder: (_) => AssessmentFormScreen(id: widget.id)),
    );
    if (mounted) _reload();
  }

  Future<void> _delete(String title) async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this assessment?'),
        content: Text('$title is removed from the list.'),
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
      final m = await ref.read(assessmentsRepoProvider).delete(widget.id);
      if (!mounted) return;
      showToast(context, m);
      nav.pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  /// The chapters of the subject; the type's cap is the website's rule.
  Future<void> _chapters(AssessmentManage m) async {
    final picked = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ChapterSheet(
        chapters: m.chapters,
        selected: {
          for (final i in asList(m.assessment['chapter_ids'])) ?asInt(i),
        },
      ),
    );
    if (picked == null || !mounted) return;
    await _run(
      () => ref.read(assessmentsRepoProvider).saveChapters(widget.id, picked),
    );
  }

  Future<void> _addMaterial() async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _MaterialDialog(id: widget.id),
    );
    if (done == true && mounted) _reload();
  }

  Future<void> _deleteMaterial(Map<String, dynamic> mat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this reading material?'),
        content: Text('${mat['title']}'),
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
    await _run(
      () => ref
          .read(assessmentsRepoProvider)
          .deleteMaterial(widget.id, asInt(mat['id']) ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(assessmentManageProvider(widget.id));
    return Scaffold(
      appBar: async.value == null
          ? AppBar(title: const Text('Assessment'))
          : null,
      body: AsyncView<AssessmentManage>(
        value: async,
        data: _body,
        errorText: 'Could not load this assessment.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: _reload,
      ),
    );
  }

  Widget _body(AssessmentManage m) {
    final a = m.assessment;
    final can = m.can;
    final published = asBool(a['published']);
    final summary = asMap(a['summary']);
    final chapterIds = {for (final i in asList(a['chapter_ids'])) ?asInt(i)};
    final chosen = [
      for (final c in m.chapters)
        if (chapterIds.contains(asInt(c['id']))) '${c['name']}',
    ];
    return RefreshIndicator(
      edgeOffset: MediaQuery.paddingOf(context).top,
      onRefresh: () async {
        _reload();
        await ref.read(assessmentManageProvider(widget.id).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          AdmHero(
            title: '${a['title']}',
            subtitle: [
              '${a['type'] ?? ''}${asInt(a['sequence_no']) == null ? '' : ' #${a['sequence_no']}'}',
              '${a['academic']}',
            ].where((s) => s.trim().isNotEmpty).join(' · '),
            bottom: 18,
            actions: [
              if (can.edit)
                IconButton(
                  tooltip: 'Edit assessment',
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: _edit,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.flag_rounded,
                      label: 'Status',
                      value: published ? 'Published' : 'Draft',
                    ),
                    AdmDetail(
                      icon: Icons.quiz_rounded,
                      label: 'Questions',
                      value: '${summary['questions'] ?? 0}',
                    ),
                    AdmDetail(
                      icon: Icons.menu_book_rounded,
                      label: 'Chapters',
                      value: '${summary['chapters'] ?? 0}',
                    ),
                    AdmDetail(
                      icon: Icons.scoreboard_rounded,
                      label: 'Total marks',
                      value: '${summary['total_marks'] ?? 0}',
                    ),
                  ],
                ),
                if (can.edit) ...[
                  const SizedBox(height: 12),
                  AdmButton(
                    label: published ? 'Move to draft' : 'Publish',
                    icon: published
                        ? Icons.unpublished_rounded
                        : Icons.publish_rounded,
                    busy: _busy,
                    onPressed: () => _run(
                      () => ref
                          .read(assessmentsRepoProvider)
                          .publish(widget.id, !published),
                    ),
                  ),
                ],
                const AdmHeading('Chapters'),
                AdmPanel(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text(
                      chosen.isEmpty
                          ? 'No chapter chosen. Questions come from the whole subject.'
                          : chosen.join(', '),
                      style: AdmText.body(),
                    ),
                    if (can.edit) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        icon: const Icon(Icons.checklist_rounded),
                        label: const Text('Choose chapters'),
                        onPressed: _busy ? null : () => _chapters(m),
                      ),
                    ],
                  ],
                ),
                const AdmHeading('Questions'),
                AdmPanel(
                  children: [
                    AdmRow(
                      leading: const AdmIconTile(Icons.quiz_rounded),
                      title: 'Questions in this assessment',
                      subtitle:
                          '${plural(summary['questions'] ?? 0, 'question')} · '
                          '${plural(summary['total_marks'] ?? 0, 'mark')}',
                      onTap: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => AssessmentQuestionsScreen(
                              id: widget.id,
                              title: '${a['title']}',
                            ),
                          ),
                        );
                        if (mounted) _reload();
                      },
                    ),
                  ],
                ),
                const AdmHeading('Reading materials'),
                AdmPanel(
                  children: [
                    if (m.materials.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          'No reading material yet.',
                          style: AdmText.small(),
                        ),
                      ),
                    for (final mat in m.materials)
                      AdmRow(
                        leading: AdmIconTile(
                          mat['kind'] == 'Link'
                              ? Icons.link_rounded
                              : Icons.attach_file_rounded,
                        ),
                        title: '${mat['title']}',
                        subtitle: '${mat['meta']}',
                        showChevron: false,
                        trailing: can.delete
                            ? IconButton(
                                tooltip: 'Remove reading material',
                                icon: const Icon(Icons.delete_outline_rounded),
                                color: Adm.bad,
                                onPressed: () => _deleteMaterial(mat),
                              )
                            : null,
                        onTap: (asStr(mat['url']) ?? '').isEmpty
                            ? null
                            : () => launchUrl(
                                Uri.parse('${mat['url']}'),
                                mode: LaunchMode.externalApplication,
                              ),
                      ),
                  ],
                ),
                if (can.add) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add reading material'),
                      onPressed: _addMaterial,
                    ),
                  ),
                ],
                if (can.delete) ...[
                  const SizedBox(height: 16),
                  AdmButton(
                    label: 'Delete assessment',
                    icon: Icons.delete_outline_rounded,
                    onPressed: () => _delete('${a['title']}'),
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

List<Object?> asList(Object? v) => v is List ? v : const [];

/// Tick the chapters of the subject; Save sends them all at once.
class _ChapterSheet extends StatefulWidget {
  const _ChapterSheet({required this.chapters, required this.selected});
  final List<Map<String, dynamic>> chapters;
  final Set<int> selected;

  @override
  State<_ChapterSheet> createState() => _ChapterSheetState();
}

class _ChapterSheetState extends State<_ChapterSheet> {
  late final Set<int> _on = {...widget.selected};

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text('Chapters', style: AdmText.title())),
          if (widget.chapters.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'This subject has no active chapter.',
                style: AdmText.small(),
              ),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in widget.chapters)
                  CheckboxListTile(
                    value: _on.contains(asInt(c['id'])),
                    title: Text('${c['name']}'),
                    onChanged: (v) => setState(() {
                      final id = asInt(c['id'])!;
                      v == true ? _on.add(id) : _on.remove(id);
                    }),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AdmButton(
              label: 'Save chapters',
              onPressed: () => Navigator.pop(context, _on.toList()),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Add a reading material: a title, and a link or a file (the website needs one).
class _MaterialDialog extends ConsumerStatefulWidget {
  const _MaterialDialog({required this.id});
  final int id;

  @override
  ConsumerState<_MaterialDialog> createState() => _MaterialDialogState();
}

class _MaterialDialogState extends ConsumerState<_MaterialDialog> {
  final _title = TextEditingController();
  final _url = TextEditingController();
  (String, String)? _file;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'gif'],
    );
    if (picked.isEmpty || !mounted) return;
    final f = picked.first;
    if (f.path == null) return;
    setState(() {
      _file = (f.path!, f.name);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Please enter the title.');
      return;
    }
    if (_url.text.trim().isEmpty && _file == null) {
      setState(() => _error = 'Add a file or a link.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = await ref
          .read(assessmentsRepoProvider)
          .addMaterial(
            widget.id,
            title: _title.text.trim(),
            url: _url.text.trim(),
            filePath: _file?.$1,
          );
      if (!mounted) return;
      showToast(context, m);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.errors.values.isEmpty
            ? e.friendly
            : e.errors.values.first.first;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add reading material'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdmInput(
            label: 'Title',
            controller: _title,
            capitalization: TextCapitalization.sentences,
          ),
          AdmInput(
            label: 'Link (optional)',
            controller: _url,
            keyboard: TextInputType.url,
          ),
          Text(_file?.$2 ?? 'No file', style: AdmText.small()),
          TextButton.icon(
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Choose file'),
            onPressed: _pick,
          ),
          Text('PDF or picture, up to 10 MB.', style: AdmText.small()),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: AdmText.small(Adm.bad)),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Saving…' : 'Add'),
      ),
    ],
  );
}
