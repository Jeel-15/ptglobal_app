import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'student_form_screen.dart';
import 'students_data.dart';

/// The website's student profile page, and the buttons the policy allows.
class StudentDetailScreen extends ConsumerStatefulWidget {
  const StudentDetailScreen({super.key, required this.id});
  final int id;

  @override
  ConsumerState<StudentDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<StudentDetailScreen> {
  bool _busy = false;

  /// Approve / reject need a reason (the website asks for it too).
  Future<String?> _askReason(String title, String action) => showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(
      title: title,
      label: 'Reason',
      action: action,
      lines: 3,
      emptyError: 'Enter a reason.',
    ),
  );

  Future<void> _decide(bool approve) async {
    final reason = await _askReason(
      approve ? 'Approve student' : 'Reject student',
      approve ? 'Approve' : 'Reject',
    );
    if (reason == null || !mounted) return;
    await _run(() async {
      final repo = ref.read(studentsRepoProvider);
      final (_, msg) = approve
          ? await repo.approve(widget.id, reason)
          : await repo.reject(widget.id, reason);
      return msg;
    });
  }

  Future<void> _verifyOtp() =>
      _run(() => ref.read(studentsRepoProvider).verifyOtp([widget.id]));

  Future<void> _password() async {
    final pw = await showDialog<String>(
      context: context,
      builder: (_) => const _TextDialog(
        title: 'Set a new password',
        label: 'New password',
        action: 'Save',
        obscure: true,
        emptyError: 'Enter a password.',
      ),
    );
    if (pw == null || !mounted) return;
    await _run(() => ref.read(studentsRepoProvider).setPassword(widget.id, pw));
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StudentFormScreen(id: widget.id)),
    );
    if (mounted) ref.invalidate(studentDetailProvider(widget.id));
  }

  Future<void> _delete(String name) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this student?'),
        content: Text('$name will be removed from the student list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Delete student'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final msg = await ref.read(studentsRepoProvider).delete(widget.id);
      if (!mounted) return;
      showToast(context, msg);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e.friendly, error: true);
    }
  }

  /// One place for "do it, show the server's words, refresh the page".
  Future<void> _run(Future<String> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final msg = await job();
      ref.invalidate(studentDetailProvider(widget.id));
      if (mounted) showToast(context, msg);
    } on ApiException catch (e) {
      if (mounted) {
        showToast(
          context,
          e.firstError('reason') ??
              e.firstError('password') ??
              e.firstError('ids') ??
              e.friendly,
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(studentDetailProvider(widget.id));
    final d = async.value;
    return Scaffold(
      // Until the student is here there is nothing to put on the band.
      appBar: d == null ? AppBar(title: const Text('Student')) : null,
      body: AsyncView<StudentDetail>(
        value: async,
        data: _body,
        errorText: 'Could not load this student.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(studentDetailProvider(widget.id)),
      ),
      bottomNavigationBar: d == null || !(_canApprove(d) || _canReject(d))
          ? null
          : _decisions(d),
    );
  }

  // Like the website's list: nothing to approve once approved, nothing to
  // reject once rejected.
  bool _canApprove(StudentDetail d) =>
      d.can.approve && d.approval != 'approved';
  bool _canReject(StudentDetail d) => d.can.reject && d.approval != 'rejected';

  Widget _decisions(StudentDetail d) => AdmBottomBar(
    child: Row(
      children: [
        if (_canReject(d))
          Expanded(
            child: OutlinedButton(
              onPressed: _busy ? null : () => _decide(false),
              style: OutlinedButton.styleFrom(foregroundColor: Adm.bad),
              child: const Text('Reject'),
            ),
          ),
        if (_canReject(d) && _canApprove(d)) const SizedBox(width: 12),
        if (_canApprove(d))
          Expanded(
            child: AdmButton(
              label: 'Approve',
              busy: _busy,
              onPressed: () => _decide(true),
            ),
          ),
      ],
    ),
  );

  Widget _body(StudentDetail d) => RefreshIndicator(
    edgeOffset: MediaQuery.paddingOf(context).top,
    onRefresh: () async {
      ref.invalidate(studentDetailProvider(widget.id));
      await ref.read(studentDetailProvider(widget.id).future);
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        _head(d),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              AdmReveal(child: _actions(d)),
              for (final (i, s) in d.sections.indexed) ...[
                AdmHeading(s.title),
                AdmReveal(
                  order: i + 1,
                  child: AdmPanel(
                    divided: true,
                    children: [
                      for (final r in s.rows)
                        AdmDetail(
                          icon: _rowIcon(r.$1, _look(s.title)),
                          label: r.$1,
                          value: r.$2,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );

  /// The icon of a section, from the server's title.
  static IconData _look(String title) {
    final t = title.toLowerCase();
    if (t.contains('account')) return Icons.person_rounded;
    if (t.contains('campus') ||
        t.contains('academic') ||
        t.contains('school')) {
      return Icons.school_rounded;
    }
    if (t.contains('address') || t.contains('location')) {
      return Icons.place_rounded;
    }
    return Icons.info_rounded;
  }

  /// The icon of one value, from its label; else the section's.
  static IconData _rowIcon(String label, IconData fallback) {
    final t = label.toLowerCase();
    const icons = [
      ('whatsapp', Icons.chat_rounded),
      ('mobile', Icons.phone_rounded),
      ('phone', Icons.phone_rounded),
      ('email', Icons.mail_rounded),
      ('board', Icons.menu_book_rounded),
      ('medium', Icons.translate_rounded),
      ('class', Icons.class_rounded),
      ('grade', Icons.class_rounded),
      ('university', Icons.account_balance_rounded),
      ('college', Icons.account_balance_rounded),
      ('school', Icons.school_rounded),
      ('degree', Icons.workspace_premium_rounded),
      ('major', Icons.auto_stories_rounded),
      ('semester', Icons.calendar_month_rounded),
      ('track', Icons.alt_route_rounded),
      ('pin', Icons.pin_drop_rounded),
      ('city', Icons.location_city_rounded),
      ('state', Icons.map_rounded),
      ('country', Icons.public_rounded),
      ('address', Icons.home_rounded),
      ('name', Icons.person_rounded),
      ('status', Icons.toggle_on_rounded),
      ('reason', Icons.chat_bubble_rounded),
      ('date', Icons.event_rounded),
      ('joined', Icons.event_rounded),
    ];
    for (final (word, icon) in icons) {
      if (t.contains(word)) return icon;
    }
    return fallback;
  }

  /// Everything one tap away: reach the person, and what the policy allows.
  Widget _actions(StudentDetail d) {
    final phone = d.phone ?? '';
    final email = d.email ?? '';
    final actions = [
      if (phone.isNotEmpty)
        AdmAction(
          icon: Icons.call_rounded,
          label: 'Call',
          onTap: () => launchUrl(Uri(scheme: 'tel', path: phone)),
        ),
      if (email.isNotEmpty)
        AdmAction(
          icon: Icons.mail_rounded,
          label: 'Email',
          onTap: () => launchUrl(Uri(scheme: 'mailto', path: email)),
        ),
      if (d.can.verifyOtp)
        AdmAction(
          icon: Icons.verified_rounded,
          label: 'Verify OTP',
          onTap: _busy ? null : _verifyOtp,
        ),
      if (d.can.password)
        AdmAction(
          icon: Icons.key_rounded,
          label: 'Set password',
          onTap: _busy ? null : _password,
        ),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return AdmPanel(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final a in actions) Expanded(child: a)],
        ),
      ],
    );
  }

  Widget _head(StudentDetail d) => AdmHero(
    title: 'Student',
    bottom: 22,
    actions: [
      if (d.can.update)
        IconButton(
          tooltip: 'Edit student',
          icon: const Icon(Icons.edit_rounded),
          onPressed: _busy ? null : _edit,
        ),
      if (d.can.delete)
        PopupMenuButton<String>(
          tooltip: 'More',
          iconColor: Colors.white,
          onSelected: (_) => _delete(d.name),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'delete',
              child: Text('Delete student', style: AdmText.body(Adm.bad)),
            ),
          ],
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        children: [
          AdmAvatar(d.name, url: d.avatarUrl, size: 84, ring: true),
          const SizedBox(height: 10),
          Text(d.name, textAlign: TextAlign.center, style: AdmText.hero()),
          if (d.campus.isNotEmpty)
            Text(
              d.campus,
              textAlign: TextAlign.center,
              style: AdmText.small(Adm.onNavySoft),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [for (final b in d.badges) AdmBadge.of(b)],
          ),
        ],
      ),
    ),
  );
}

/// A small "type something, then confirm" dialog. It owns its text box, so the
/// box is never used after it is gone.
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.emptyError,
    this.lines = 1,
    this.obscure = false,
  });
  final String title;
  final String label;
  final String action;
  final String emptyError;
  final int lines;
  final bool obscure;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _c.text.trim();
    if (text.isEmpty) {
      setState(() => _error = widget.emptyError);
      return;
    }
    Navigator.pop(context, widget.obscure ? _c.text : text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: SizedBox(
      width: 320,
      child: AdmInput(
        label: widget.label,
        controller: _c,
        lines: widget.lines,
        obscure: widget.obscure,
        errorText: _error,
        // The message goes as soon as the person starts typing.
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        action: TextInputAction.done,
        onSubmitted: widget.lines > 1 ? null : (_) => _submit(),
        capitalization: widget.obscure
            ? TextCapitalization.none
            : TextCapitalization.sentences,
        autofill: widget.obscure ? const [AutofillHints.newPassword] : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: Text(widget.action)),
    ],
  );
}
