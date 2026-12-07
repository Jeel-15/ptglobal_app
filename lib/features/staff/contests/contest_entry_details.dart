import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/files.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';

String _v(Object? o) {
  final s = o == null ? '' : '$o'.trim();
  return s.isEmpty ? '—' : s;
}

Future<String?> askBlockReason(BuildContext context) =>
    _askReason(context, 'Block this certificate?');

Future<String?> _askReason(BuildContext context, String title) =>
    showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(title: title),
    );

/// Owns its text box, so it is only disposed once the dialog is gone.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title});
  final String title;

  @override
  State<_ReasonDialog> createState() => _ReasonState();
}

class _ReasonState extends State<_ReasonDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _c,
      maxLength: 255,
      decoration: const InputDecoration(labelText: 'Reason'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () {
          final r = _c.text.trim();
          Navigator.pop(context, r.isEmpty ? null : r);
        },
        child: const Text('Block'),
      ),
    ],
  );
}

/// One quiz attempt: the student, score, ranks, subject scores and the
/// certificate, with Block / Unblock certificate when the role may.
class AttemptDetailScreen extends ConsumerStatefulWidget {
  const AttemptDetailScreen({
    super.key,
    required this.id,
    required this.attempt,
  });
  final int id;
  final int attempt;

  @override
  ConsumerState<AttemptDetailScreen> createState() => _AttemptState();
}

class _AttemptState extends ConsumerState<AttemptDetailScreen> {
  bool _busy = false;
  (int, int) get _key => (widget.id, widget.attempt);

  Future<void> _block(bool block) async {
    String? reason;
    if (block) {
      reason = await _askReason(context, 'Block this certificate?');
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final m = await ref
          .read(contestsRepoProvider)
          .blockAttemptCertificate(widget.id, widget.attempt, block, reason);
      if (!mounted) return;
      showToast(context, m);
      ref.invalidate(contestAttemptProvider(_key));
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contestAttemptProvider(_key));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Attempt')) : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: _body,
        errorText: 'Could not load this attempt.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestAttemptProvider(_key)),
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final ranks = asMap(d['ranks']);
    final cert = asMap(d['certificate']);
    final subjects = asMapList(d['subject_scores']);
    final can = asBool(asMap(d['can'])['block_certificate']);
    final blocked = asBool(d['certificate_blocked']);
    final status = asStr(d['status']) ?? '';
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        AdmHero(
          title: 'Attempt',
          bottom: 22,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              children: [
                Text(
                  _v(d['student']),
                  textAlign: TextAlign.center,
                  style: AdmText.hero(),
                ),
                Text(
                  [
                    d['level'],
                    d['category'],
                  ].where((e) => e != null && '$e' != '—').join(' · '),
                  style: AdmText.small(Adm.onNavySoft),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    AdmBadge(status),
                    if (status == 'Submitted')
                      AdmBadge(
                        asBool(d['passed']) ? 'Passed' : 'Not passed',
                        tone: asBool(d['passed'])
                            ? AdmTone.ok
                            : AdmTone.neutral,
                      ),
                    if (blocked)
                      const AdmBadge('Certificate blocked', tone: AdmTone.bad),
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
              const AdmHeading('Result'),
              AdmPanel(
                divided: true,
                children: [
                  AdmDetail(
                    icon: Icons.percent_rounded,
                    label: 'Score',
                    value: d['percent'] == null
                        ? '—'
                        : '${d['percent']}%  (${d['score']}/${d['max_score']})',
                  ),
                  AdmDetail(
                    icon: Icons.flag_rounded,
                    label: 'Pass mark',
                    value: d['pass_percent'] == null
                        ? '—'
                        : '${d['pass_percent']}%',
                  ),
                  AdmDetail(
                    icon: Icons.timer_rounded,
                    label: 'Time taken',
                    value: _v(d['time_label']),
                  ),
                  AdmDetail(
                    icon: Icons.checklist_rounded,
                    label: 'Answered',
                    value: '${d['answers_count']} of ${d['questions_count']}',
                  ),
                ],
              ),
              const AdmHeading('Rank'),
              AdmPanel(
                divided: true,
                children: [
                  for (final e in const [
                    ('national', 'National'),
                    ('state', 'State'),
                    ('district', 'District'),
                    ('category', 'Category'),
                  ])
                    AdmDetail(
                      icon: Icons.emoji_events_rounded,
                      label: e.$2,
                      value: ranks[e.$1] == null ? '—' : '#${ranks[e.$1]}',
                    ),
                ],
              ),
              if (subjects.isNotEmpty) ...[
                const AdmHeading('Subjects'),
                AdmPanel(
                  divided: true,
                  children: [
                    for (final s in subjects)
                      AdmDetail(
                        icon: Icons.menu_book_rounded,
                        label: _v(s['subject']),
                        value: '${s['percent']}%  (${s['score']}/${s['max']})',
                      ),
                  ],
                ),
              ],
              const AdmHeading('Student'),
              AdmPanel(
                divided: true,
                children: [
                  AdmDetail(
                    icon: Icons.mail_rounded,
                    label: 'Email',
                    value: _v(d['email']),
                  ),
                  AdmDetail(
                    icon: Icons.phone_rounded,
                    label: 'Phone',
                    value: _v(d['phone']),
                  ),
                  AdmDetail(
                    icon: Icons.school_rounded,
                    label: 'Campus',
                    value: _v(d['campus']),
                  ),
                  AdmDetail(
                    icon: Icons.class_rounded,
                    label: 'Class',
                    value: _v(d['class_label']),
                  ),
                ],
              ),
              const AdmHeading('Times'),
              AdmPanel(
                divided: true,
                children: [
                  AdmDetail(
                    icon: Icons.play_arrow_rounded,
                    label: 'Started',
                    value: _v(d['started_full']),
                  ),
                  AdmDetail(
                    icon: Icons.stop_rounded,
                    label: 'Submitted',
                    value: _v(d['submitted_full']),
                  ),
                ],
              ),
              if (cert.isNotEmpty) ...[
                const AdmHeading('Certificate'),
                AdmPanel(
                  divided: true,
                  children: [
                    AdmDetail(
                      icon: Icons.workspace_premium_rounded,
                      label: _v(cert['type']),
                      value: _v(cert['issued_at']),
                    ),
                    AdmRow(
                      icon: Icons.open_in_new_rounded,
                      title: 'View certificate',
                      onTap: () => launchUrl(
                        Uri.parse('${cert['verify_url']}'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ],
                ),
              ],
              if (blocked &&
                  (asStr(d['certificate_block_reason']) ?? '').isNotEmpty) ...[
                const AdmHeading('Block reason'),
                AdmPanel(
                  padding: const EdgeInsets.all(14),
                  children: [
                    Text(
                      '${d['certificate_block_reason']}',
                      style: AdmText.body(),
                    ),
                  ],
                ),
              ],
              if (can && status == 'Submitted') ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _busy ? null : () => _block(!blocked),
                  child: Text(
                    blocked ? 'Unblock certificate' : 'Block certificate',
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One uploaded entry: who made it, the file, the status, and (with the
/// permission) Exhibit / Winner and Replace file.
class SubmissionDetailScreen extends ConsumerStatefulWidget {
  const SubmissionDetailScreen({
    super.key,
    required this.id,
    required this.submission,
  });
  final int id;
  final int submission;

  @override
  ConsumerState<SubmissionDetailScreen> createState() => _SubState();
}

class _SubState extends ConsumerState<SubmissionDetailScreen> {
  bool _busy = false;
  (int, int) get _key => (widget.id, widget.submission);

  Future<void> _run(Future<String> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final m = await job();
      if (!mounted) return;
      showToast(context, m);
      ref.invalidate(contestSubmissionProvider(_key));
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openFile(Map<String, dynamic> d) async {
    final msg = await openApiFile(
      ref,
      '/console/contests/${widget.id}/submissions/${widget.submission}/file',
      _v(d['file_name']) == '—' ? 'entry' : '${d['file_name']}',
    );
    if (msg != null && mounted) showToast(context, msg, error: true);
  }

  Future<void> _replace() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (picked.isEmpty || !mounted) return;
    final f = picked.first;
    final path = f.path;
    if (path == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Replace the entry file?'),
        content: Text(
          '${f.name} (${(File(path).lengthSync() / 1024).round()} KB) will replace the student\'s file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref
          .read(contestsRepoProvider)
          .replaceFile(widget.id, widget.submission, path, f.name),
    );
  }

  Future<void> _manage(Map<String, dynamic> d) async {
    final body = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ManageSheet(d: d),
    );
    if (body == null || !mounted) return;
    await _run(
      () => ref
          .read(contestsRepoProvider)
          .exhibit(widget.id, widget.submission, body),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contestSubmissionProvider(_key));
    return Scaffold(
      appBar: async.value == null ? AppBar(title: const Text('Entry')) : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: _body,
        errorText: 'Could not load this entry.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contestSubmissionProvider(_key)),
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final status = asStr(d['status']) ?? '';
    final manage = asBool(d['can_manage']);
    final hasFile = (asStr(d['file_url']) ?? '').isNotEmpty;
    final canGallery =
        asBool(d['can_be_exhibited']) || asBool(d['is_exhibited']);
    final canWinner = asBool(d['can_be_winner']) || asBool(d['is_winner']);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        AdmHero(
          title: 'Entry',
          bottom: 22,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              children: [
                Text(
                  _v(d['student']),
                  textAlign: TextAlign.center,
                  style: AdmText.hero(),
                ),
                Text(
                  _v(d['file_reference']),
                  style: AdmText.small(Adm.onNavySoft),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    AdmBadge(status),
                    if (asBool(d['is_winner']))
                      AdmBadge(
                        'Winner #${d['winner_rank'] ?? '—'}',
                        tone: AdmTone.ok,
                      ),
                    if (asBool(d['is_exhibited'])) const AdmBadge('Exhibited'),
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
              const AdmHeading('File'),
              AdmPanel(
                divided: true,
                children: [
                  AdmDetail(
                    icon: Icons.insert_drive_file_rounded,
                    label: 'Name',
                    value: _v(d['file_name']),
                  ),
                  AdmDetail(
                    icon: Icons.data_usage_rounded,
                    label: 'Size',
                    value: _v(d['size_label']),
                  ),
                  AdmDetail(
                    icon: Icons.schedule_rounded,
                    label: 'Submitted',
                    value: _v(d['submitted_full']),
                  ),
                  if (hasFile)
                    AdmRow(
                      icon: Icons.open_in_new_rounded,
                      title: 'Open file',
                      onTap: () => _openFile(d),
                    ),
                ],
              ),
              const AdmHeading('Student'),
              AdmPanel(
                divided: true,
                children: [
                  AdmDetail(
                    icon: Icons.category_rounded,
                    label: 'Category',
                    value: _v(d['category']),
                  ),
                  AdmDetail(
                    icon: Icons.mail_rounded,
                    label: 'Email',
                    value: _v(d['email']),
                  ),
                  AdmDetail(
                    icon: Icons.phone_rounded,
                    label: 'Phone',
                    value: _v(d['phone']),
                  ),
                  AdmDetail(
                    icon: Icons.school_rounded,
                    label: 'Campus',
                    value: _v(d['campus']),
                  ),
                  AdmDetail(
                    icon: Icons.class_rounded,
                    label: 'Class',
                    value: _v(d['class_label']),
                  ),
                ],
              ),
              if (manage) ...[
                const SizedBox(height: 16),
                if (canGallery || canWinner)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _manage(d),
                    child: Text(
                      canGallery ? 'Gallery and winner' : 'Mark winner',
                    ),
                  ),
                if (asBool(d['can_replace_file']))
                  OutlinedButton(
                    onPressed: _busy ? null : _replace,
                    child: const Text('Replace file'),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ManageSheet extends StatefulWidget {
  const _ManageSheet({required this.d});
  final Map<String, dynamic> d;

  @override
  State<_ManageSheet> createState() => _ManageState();
}

class _ManageState extends State<_ManageSheet> {
  late bool _exhibit = asBool(widget.d['is_exhibited']);
  late bool _auction = asBool(widget.d['auction_enabled']);
  late bool _winner = asBool(widget.d['is_winner']);
  late final _rank = TextEditingController(
    text: widget.d['winner_rank'] == null ? '' : '${widget.d['winner_rank']}',
  );
  late final _note = TextEditingController(
    text: asStr(widget.d['auction_note']) ?? '',
  );
  late final _start = TextEditingController(
    text: asStr(widget.d['auction_start_at']) ?? '',
  );
  late final _end = TextEditingController(
    text: asStr(widget.d['auction_end_at']) ?? '',
  );

  @override
  void dispose() {
    _rank.dispose();
    _note.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final canGallery =
        asBool(d['can_be_exhibited']) || asBool(d['is_exhibited']);
    final canWinner = asBool(d['can_be_winner']) || asBool(d['is_winner']);
    return Padding(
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
            if (canGallery) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show in the public gallery'),
                value: _exhibit,
                onChanged: (v) => setState(() => _exhibit = v),
              ),
              if (_exhibit) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auction'),
                  value: _auction,
                  onChanged: (v) => setState(() => _auction = v),
                ),
                if (_auction) ...[
                  TextField(
                    controller: _start,
                    decoration: const InputDecoration(
                      labelText: 'Auction start (YYYY-MM-DD HH:MM)',
                    ),
                  ),
                  TextField(
                    controller: _end,
                    decoration: const InputDecoration(
                      labelText: 'Auction end (YYYY-MM-DD HH:MM)',
                    ),
                  ),
                ],
                TextField(
                  controller: _note,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Note'),
                ),
              ],
            ],
            if (canWinner) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Winner'),
                value: _winner,
                onChanged: (v) => setState(() => _winner = v),
              ),
              if (_winner)
                TextField(
                  controller: _rank,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Rank (1, 2, 3...)',
                  ),
                ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'is_exhibited': canGallery && _exhibit,
                'auction_enabled': canGallery && _exhibit && _auction,
                if (_exhibit && _auction && _start.text.trim().isNotEmpty)
                  'auction_start_at': _start.text.trim(),
                if (_exhibit && _auction && _end.text.trim().isNotEmpty)
                  'auction_end_at': _end.text.trim(),
                if (_exhibit && _note.text.trim().isNotEmpty)
                  'auction_note': _note.text.trim(),
                'is_winner': canWinner && _winner,
                if (_winner && _rank.text.trim().isNotEmpty)
                  'winner_rank': int.tryParse(_rank.text.trim()),
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
