import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'certificate_templates_data.dart';

/// The website's Add / Edit certificate template window: name, code, paper,
/// who it is for, status, default flag, background picture and a remark.
/// A role that may not edit sees the template read-only.
class CertificateTemplateFormScreen extends ConsumerStatefulWidget {
  const CertificateTemplateFormScreen({
    super.key,
    this.template,
    required this.can,
    required this.orientations,
    required this.holders,
  });
  final Map<String, dynamic>? template;
  final TemplateCan can;
  final List<Map<String, dynamic>> orientations;
  final List<Map<String, dynamic>> holders;

  @override
  ConsumerState<CertificateTemplateFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<CertificateTemplateFormScreen> {
  late final Map<String, dynamic> _t = widget.template ?? const {};
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: asStr(_t['name']) ?? ''),
    'code': TextEditingController(text: asStr(_t['code']) ?? ''),
    'remarks': TextEditingController(text: asStr(_t['remarks']) ?? ''),
  };
  late String _orientation = asStr(_t['orientation']) ?? 'portrait';
  late String _holder = asStr(_t['holder']) ?? 'student';
  late bool _default = asBool(_t['is_default']);
  late bool _active = widget.template == null || asInt(_t['status']) == 1;
  String? _picked; // a picture chosen on this phone
  bool _removed = false; // the saved picture is to be taken off
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.template != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_t['id']);
  String? get _saved => _removed ? null : asStr(_t['background_url']);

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

  String _word(List<Map<String, dynamic>> l, String k) =>
      l.where((o) => o['key'] == k).map((o) => '${o['label']}').firstOrNull ??
      k;

  Future<void> _pick(
    String title,
    List<Map<String, dynamic>> opts,
    String cur,
    void Function(String) set,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title, style: AdmText.title())),
            for (final o in opts)
              ListTile(
                title: Text('${o['label']}'),
                trailing: cur == o['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => set(v));
  }

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (x == null || !mounted) return;
    _change(() {
      _picked = x.path;
      _removed = false;
      _errors.remove('background');
    });
  }

  String? _check() {
    if (_c['name']!.text.trim().isEmpty) return 'Please enter the name.';
    if (_c['name']!.text.trim().length > 150) {
      return 'The name may be 150 characters at most.';
    }
    if (_c['code']!.text.trim().isEmpty) return 'Please enter the code.';
    if (_c['code']!.text.trim().length > 50) {
      return 'The code may be 50 characters at most.';
    }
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
      final m = await ref.read(certificateTemplatesRepoProvider).save(_id, {
        'name': _c['name']!.text.trim(),
        'code': _c['code']!.text.trim().toUpperCase(),
        'orientation': _orientation,
        'holder': _holder,
        'status': _active ? '1' : '0',
        'is_default': _default ? '1' : '0',
        'remarks': _c['remarks']!.text.trim(),
        if (_removed && _picked == null) 'remove_background': '1',
      }, background: _picked);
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
        title: const Text('Delete this certificate template?'),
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
      final m = await ref.read(certificateTemplatesRepoProvider).delete(_id!);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      // e.g. the default template cannot be deleted.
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
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _picture() {
    final saved = _saved;
    final Widget image;
    if (_picked != null) {
      image = Image.file(File(_picked!), fit: BoxFit.cover);
    } else if (saved != null) {
      image = Image.network(
        saved,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Center(child: Icon(Icons.image_not_supported_outlined)),
      );
    } else {
      image = const Center(child: Icon(Icons.image_outlined, size: 32));
    }
    final has = _picked != null || saved != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Background image (optional)', style: AdmText.label()),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: ColoredBox(color: Adm.line, child: image),
            ),
          ),
          if (_writable)
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(has ? 'Change picture' : 'Choose picture'),
                  onPressed: _pickImage,
                ),
                if (has)
                  TextButton.icon(
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Remove picture'),
                    onPressed: () => _change(() {
                      _picked = null;
                      _removed = true;
                    }),
                  ),
              ],
            ),
          if (_error('background') != null)
            Text(_error('background')!, style: AdmText.small(Adm.bad)),
          Text(
            'Used behind the certificate content. Leave empty for a plain sheet. JPG or PNG, up to 4 MB.',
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
                label: _edit ? 'Save changes' : 'Save certificate template',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable
                      ? 'Edit certificate template'
                      : 'Certificate template')
                : 'Add certificate template',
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
                      _input('name', 'Name', cap: TextCapitalization.words),
                      _input(
                        'code',
                        'Code',
                        cap: TextCapitalization.characters,
                      ),
                      AdmSelect(
                        label: 'Orientation',
                        value: _word(widget.orientations, _orientation),
                        errorText: _error('orientation'),
                        onTap: _writable
                            ? () => _pick(
                                'Orientation',
                                widget.orientations,
                                _orientation,
                                (v) => _orientation = v,
                              )
                            : null,
                      ),
                      AdmSelect(
                        label: 'For',
                        value: _word(widget.holders, _holder),
                        errorText: _error('holder'),
                        onTap: _writable
                            ? () => _pick(
                                'For',
                                widget.holders,
                                _holder,
                                (v) => _holder = v,
                              )
                            : null,
                      ),
                      _picture(),
                      _input(
                        'remarks',
                        'Remark (optional)',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Default template', style: AdmText.body()),
                        subtitle: Text(
                          'Used when a contest has none chosen. Only for Student.',
                          style: AdmText.small(),
                        ),
                        value: _default,
                        onChanged: _writable
                            ? (v) => _change(() => _default = v)
                            : null,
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
                      label: 'Delete certificate template',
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
