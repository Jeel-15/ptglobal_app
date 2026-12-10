import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'email_templates_data.dart';

/// The website's Add / Edit email template window. Loads the event codes and
/// {{variables}}, and the whole template when editing (the list has no body).
class EmailTemplateFormScreen extends ConsumerWidget {
  const EmailTemplateFormScreen({super.key, this.id, required this.can});
  final int? id;
  final EmailTemplateCan can;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(emailTemplateOptionsProvider);
    final one = id == null
        ? const AsyncData<Map<String, dynamic>>(<String, dynamic>{})
        : ref.watch(emailTemplateProvider(id!));
    Widget wait(Widget child) => Scaffold(
      appBar: AppBar(title: const Text('Email template')),
      body: child,
    );
    if (options.hasError || one.hasError) {
      return wait(
        Center(
          child: TextButton(
            onPressed: () {
              ref.invalidate(emailTemplateOptionsProvider);
              if (id != null) ref.invalidate(emailTemplateProvider(id!));
            },
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      );
    }
    final o = options.value;
    final t = one.value;
    if (o == null || t == null) {
      return wait(
        const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      );
    }
    return _Form(id: id, template: t, options: o, can: can);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({
    required this.id,
    required this.template,
    required this.options,
    required this.can,
  });
  final int? id;
  final Map<String, dynamic> template;
  final EmailTemplateOptions options;
  final EmailTemplateCan can;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _t = widget.template;
  late final Map<String, TextEditingController> _c = {
    for (final f in const ['name', 'subject', 'body', 'cc', 'bcc', 'remarks'])
      f: TextEditingController(text: asStr(_t[f]) ?? ''),
  };
  late String _code = asStr(_t['code']) ?? '';
  late bool _active = widget.id == null || asInt(_t['status']) == 1;
  (String, String)? _file; // path, name
  bool _removeFile = false;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.id != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  String? get _savedName => _removeFile ? null : asStr(_t['attachment_name']);

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  String? _error(String f) => _errors[f]?.first;
  String _text(String f) => _c[f]!.text.trim();

  String _codeLabel() {
    for (final t in widget.options.triggers) {
      if (t['code'] == _code) return '${t['label']} ($_code)';
    }
    return _code;
  }

  /// A known event, or a new code typed by hand (snake_case, like the website).
  Future<void> _pickCode() async {
    FocusScope.of(context).unfocus();
    final triggers = widget.options.triggers;
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: 'Event code',
        search: true,
        allowOther: true,
        selectedId: triggers.indexWhere((t) => t['code'] == _code) + 1,
        load: (q) async => [
          for (var i = 0; i < triggers.length; i++)
            if ('${triggers[i]['label']} ${triggers[i]['code']}'
                .toLowerCase()
                .contains(q.toLowerCase()))
              Opt(i + 1, '${triggers[i]['label']} (${triggers[i]['code']})'),
        ],
      ),
    );
    if (o == null || !mounted) return;
    _change(() {
      _errors.remove('code');
      if (o.id == PickerSheet.otherId) {
        _code = o.text
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
            .replaceAll(RegExp(r'^_+|_+$'), '');
      } else {
        final t = triggers[o.id - 1];
        _code = '${t['code']}';
        // As on the website: a known event names an empty template.
        if (_text('name').isEmpty) _c['name']!.text = '${t['label']}';
      }
    });
  }

  /// The website's variable panel: tap a tag to put {{tag}} in the subject or
  /// body at the cursor. Tags recommended for the chosen event come first.
  Future<void> _variables() async {
    FocusScope.of(context).unfocus();
    final recommended = widget.options.byTrigger[_code] ?? const <String>[];
    final pick = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _VariablesSheet(
        groups: widget.options.groups,
        recommended: recommended,
      ),
    );
    if (pick == null || !mounted) return;
    final c = _c[pick.$1]!;
    final token = '{{${pick.$2}}}';
    final sel = c.selection;
    final at = sel.isValid ? sel.start : c.text.length;
    final end = sel.isValid ? sel.end : at;
    _change(() {
      c.value = TextEditingValue(
        text: c.text.replaceRange(at, end, token),
        selection: TextSelection.collapsed(offset: at + token.length),
      );
      _errors.remove(pick.$1);
    });
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'jpg',
        'jpeg',
        'png',
        'webp',
      ],
    );
    if (picked.isEmpty || !mounted) return;
    final f = picked.first;
    final path = f.path;
    if (path == null) return;
    _change(() {
      _file = (path, f.name);
      _removeFile = false;
      _errors.remove('attachment');
    });
  }

  String? _check() {
    if (_text('name').isEmpty) return 'Please enter template name.';
    if (_code.isEmpty) return 'Please enter or select an event code.';
    if (_text('subject').isEmpty) return 'Please enter email subject.';
    if (_text('body').isEmpty) return 'Please enter email body.';
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final problem = _check();
    if (problem != null) {
      setState(() => _note = problem);
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _note = null;
    });
    try {
      final m = await ref.read(emailTemplatesRepoProvider).save(widget.id, {
        'name': _text('name'),
        'code': _code,
        'subject': _text('subject'),
        'body': _text('body'),
        'cc': _text('cc'),
        'bcc': _text('bcc'),
        'remarks': _text('remarks'),
        'status': _active ? '1' : '0',
        if (_removeFile && _file == null) 'remove_attachment': '1',
      }, attachment: _file?.$1);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final first = e.errors.values.isEmpty
          ? null
          : e.errors.values.first.first;
      setState(() {
        _busy = false;
        _errors = {...e.errors};
        _note = first ?? e.friendly;
      });
    }
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this email template?'),
        content: Text('${_t['name']} is removed from the list.'),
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
      final m = await ref.read(emailTemplatesRepoProvider).delete(widget.id!);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    }
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('What you typed here has not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      setState(() => _dirty = false);
      nav.pop();
    }
  }

  Widget _input(
    String f,
    String label, {
    int lines = 1,
    TextInputType? keyboard,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    keyboard: keyboard,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _attachment() {
    final name = _file?.$2 ?? _savedName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Attachment (optional)', style: AdmText.label()),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.attach_file_rounded, color: Adm.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(name ?? 'No file', style: AdmText.body())),
            ],
          ),
          if (_writable)
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.upload_file_rounded),
                  label: Text(name == null ? 'Choose file' : 'Change file'),
                  onPressed: _pickFile,
                ),
                if (name != null)
                  TextButton.icon(
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Remove file'),
                    onPressed: () => _change(() {
                      _file = null;
                      _removeFile = true;
                    }),
                  ),
              ],
            ),
          if (_error('attachment') != null)
            Text(_error('attachment')!, style: AdmText.small(Adm.bad)),
          Text(
            'PDF, DOC, DOCX or a picture, up to 5 MB.',
            style: AdmText.small(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _leave();
    },
    child: Scaffold(
      bottomNavigationBar: _writable
          ? AdmBottomBar(
              note: _note,
              child: AdmButton(
                label: _edit ? 'Save changes' : 'Save email template',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable ? 'Edit email template' : 'Email template')
                : 'Add email template',
            subtitle: _edit ? asStr(_t['name']) : null,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdmPanel(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    children: [
                      AdmSelect(
                        label: 'Event code',
                        value: _code.isEmpty ? null : _codeLabel(),
                        errorText: _error('code'),
                        onTap: _writable ? _pickCode : null,
                      ),
                      _input(
                        'name',
                        'Template name',
                        cap: TextCapitalization.sentences,
                      ),
                      _input('subject', 'Subject'),
                      if (_writable)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.data_object_rounded),
                            label: const Text('Insert variable'),
                            onPressed: _variables,
                          ),
                        ),
                      _input('body', 'Body (HTML)', lines: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(
                          'Write the mail as HTML, for example <p>Hello {{student_name}}</p>. The website removes anything unsafe when it saves.',
                          style: AdmText.small(),
                        ),
                      ),
                      _input(
                        'cc',
                        'CC (optional)',
                        keyboard: TextInputType.emailAddress,
                      ),
                      _input(
                        'bcc',
                        'BCC (optional)',
                        keyboard: TextInputType.emailAddress,
                      ),
                      _attachment(),
                      _input(
                        'remarks',
                        'Remark (optional)',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Active', style: AdmText.body()),
                        value: _active,
                        onChanged: _writable
                            ? (v) => _change(() => _active = v)
                            : null,
                      ),
                    ],
                  ),
                  if (_edit && widget.can.delete) ...[
                    const SizedBox(height: 20),
                    AdmButton(
                      label: 'Delete email template',
                      icon: Icons.delete_outline_rounded,
                      onPressed: _delete,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Tags grouped as on the website; picks where to put the tag, then the tag.
class _VariablesSheet extends StatefulWidget {
  const _VariablesSheet({required this.groups, required this.recommended});
  final List<Map<String, dynamic>> groups;
  final List<String> recommended;

  @override
  State<_VariablesSheet> createState() => _VariablesSheetState();
}

class _VariablesSheetState extends State<_VariablesSheet> {
  String _into = 'body';

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          Text('Insert variable', style: AdmText.title()),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'body', label: Text('In body')),
              ButtonSegment(value: 'subject', label: Text('In subject')),
            ],
            selected: {_into},
            onSelectionChanged: (s) => setState(() => _into = s.first),
          ),
          if (widget.recommended.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Suggested for this event', style: AdmText.label()),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in widget.recommended) _chip(k, suggested: true),
              ],
            ),
          ],
          for (final g in widget.groups) ...[
            const SizedBox(height: 14),
            Text('${g['label']}', style: AdmText.label()),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in asMapList(g['vars']))
                  _chip('${v['key']}', hint: '${v['label']}'),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  Widget _chip(String key, {String? hint, bool suggested = false}) => Tooltip(
    message: hint ?? key,
    child: ActionChip(
      label: Text('{{$key}}'),
      backgroundColor: suggested ? Adm.navy.withValues(alpha: 0.08) : null,
      onPressed: () => Navigator.pop(context, (_into, key)),
    ),
  );
}
