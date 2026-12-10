import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contact_inquiries_data.dart';

/// One contact inquiry: who wrote, what they wrote, and for a role that may
/// edit the status and a private note. Opening a New inquiry marks it Read
/// (the website does the same for a role that may edit).
class ContactInquiryScreen extends ConsumerWidget {
  const ContactInquiryScreen({super.key, required this.id, required this.can});
  final int id;
  final InquiryCan can;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contactInquiryProvider(id));
    final d = async.value;
    return Scaffold(
      appBar: d == null ? AppBar(title: const Text('Inquiry')) : null,
      body: AsyncView<Map<String, dynamic>>(
        value: async,
        data: (i) => _Body(inquiry: i, can: can),
        errorText: 'Could not load this inquiry.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(contactInquiryProvider(id)),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.inquiry, required this.can});
  final Map<String, dynamic> inquiry;
  final InquiryCan can;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  static const _statuses = [
    ('new', 'New'),
    ('read', 'Read'),
    ('replied', 'Replied'),
    ('closed', 'Closed'),
  ];
  late final Map<String, dynamic> _i = widget.inquiry;
  late final _note = TextEditingController(text: asStr(_i['admin_note']) ?? '');
  late String _status = asStr(_i['status']) ?? 'new';
  String? _error;
  bool _busy = false;
  bool _dirty = false;

  int get _id => asInt(_i['id']) ?? 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickStatus() async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Status', style: AdmText.title())),
            for (final s in _statuses)
              ListTile(
                title: Text(s.$2),
                trailing: _status == s.$1
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, s.$1),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) {
      setState(() {
        _status = v;
        _dirty = true;
        _error = null;
      });
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = await ref
          .read(contactInquiriesRepoProvider)
          .update(_id, _status, _note.text.trim());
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

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this inquiry?'),
        content: Text('The message from ${_i['name']} is removed.'),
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
      final m = await ref.read(contactInquiriesRepoProvider).delete(_id);
      if (!mounted) return;
      showToast(context, m);
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = asStr(_i['phone']) ?? '';
    final email = asStr(_i['email']) ?? '';
    final word = _statuses.where((s) => s.$1 == _status).first.$2;
    return PopScope(
      canPop: true,
      child: Scaffold(
        bottomNavigationBar: widget.can.edit
            ? AdmBottomBar(
                note: _error,
                child: AdmButton(
                  label: 'Save',
                  busy: _busy,
                  onPressed:
                      _dirty ||
                          _note.text.trim() != (asStr(_i['admin_note']) ?? '')
                      ? _save
                      : null,
                ),
              )
            : null,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            AdmHero(
              title: '${_i['name']}',
              subtitle: '${_i['subject_label']} · ${_i['created_at']}',
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              bottom: 14,
              actions: [
                if (phone.isNotEmpty)
                  IconButton(
                    tooltip: 'Call',
                    icon: const Icon(Icons.call_rounded),
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                  ),
                if (email.isNotEmpty)
                  IconButton(
                    tooltip: 'Email',
                    icon: const Icon(Icons.mail_rounded),
                    onPressed: () =>
                        launchUrl(Uri(scheme: 'mailto', path: email)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AdmHeading('Message'),
                  AdmPanel(
                    padding: const EdgeInsets.all(14),
                    children: [
                      SelectableText(
                        asStr(_i['message']) ?? '',
                        style: AdmText.body(),
                      ),
                    ],
                  ),
                  const AdmHeading('From'),
                  AdmPanel(
                    divided: true,
                    children: [
                      AdmDetail(
                        icon: Icons.person_rounded,
                        label: 'Name',
                        value: '${_i['name']}',
                      ),
                      AdmDetail(
                        icon: Icons.mail_rounded,
                        label: 'Email',
                        value: email.isEmpty ? '—' : email,
                      ),
                      AdmDetail(
                        icon: Icons.phone_rounded,
                        label: 'Phone',
                        value: phone.isEmpty ? '—' : phone,
                      ),
                    ],
                  ),
                  const AdmHeading('Follow-up'),
                  AdmPanel(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    children: [
                      AdmSelect(
                        label: 'Status',
                        value: word,
                        onTap: widget.can.edit ? _pickStatus : null,
                      ),
                      AdmInput(
                        label: 'Admin note (private)',
                        controller: _note,
                        lines: 4,
                        capitalization: TextCapitalization.sentences,
                        enabled: widget.can.edit,
                        onChanged: (_) => setState(() => _error = null),
                      ),
                    ],
                  ),
                  if (widget.can.delete) ...[
                    const SizedBox(height: 20),
                    AdmButton(
                      label: 'Delete inquiry',
                      icon: Icons.delete_outline_rounded,
                      onPressed: _delete,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
