import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'roles_data.dart';

/// The website's "Form fields" window for a role: the extra boxes the staff
/// form asks for when this role is chosen.
class RoleFieldsScreen extends ConsumerWidget {
  const RoleFieldsScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(roleFieldsProvider(id));
    final d = async.value;
    if (d != null) return _Window(id: id, data: d);
    return Scaffold(
      appBar: AppBar(title: const Text('Form fields')),
      body: AsyncView<RoleFields>(
        value: async,
        data: (_) => const SizedBox(),
        errorText: 'Could not load the form fields.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () => ref.invalidate(roleFieldsProvider(id)),
      ),
    );
  }
}

class _Window extends ConsumerStatefulWidget {
  const _Window({required this.id, required this.data});
  final int id;
  final RoleFields data;

  @override
  ConsumerState<_Window> createState() => _WindowState();
}

class _WindowState extends ConsumerState<_Window> {
  late final List<RoleFieldDef> _fields = [
    for (final f in widget.data.fields) f.copy(),
  ];
  late final String _start = _snapshot();
  bool _busy = false;
  String? _note;

  String _snapshot() =>
      jsonEncode([for (final (i, f) in _fields.indexed) f.toJson(i + 1)]);

  bool get _changed => _snapshot() != _start;
  bool get _canEdit => widget.data.canEdit;

  static String _snake(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  Future<void> _edit(RoleFieldDef? f) async {
    final out = await showModalBottomSheet<RoleFieldDef>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _Editor(field: f?.copy()),
    );
    if (out == null) return;
    final key = out.id == null && out.key.isEmpty ? _snake(out.label) : out.key;
    out.key = key;
    final clash = _fields.any((x) => x != f && x.key == key);
    if (key.isEmpty || clash) {
      if (mounted) {
        showToast(
          context,
          key.isEmpty
              ? 'Give the field a name.'
              : 'Another field already has this name.',
          error: true,
        );
      }
      return;
    }
    setState(() {
      _note = null;
      if (f == null) {
        _fields.add(out);
      } else {
        _fields[_fields.indexOf(f)] = out;
      }
    });
  }

  Future<void> _remove(RoleFieldDef f) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this field?'),
        content: Text(
          '"${f.label}" will no longer be asked for this role once you '
          'save. Values already saved for people are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure == true) setState(() => _fields.remove(f));
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final msg = await ref
          .read(rolesRepoProvider)
          .saveFields(widget.id, _fields);
      if (!mounted) return;
      showToast(context, msg);
      ref.invalidate(roleFieldsProvider(widget.id));
      ref.invalidate(roleDetailProvider(widget.id));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _note = e.errors.values.firstOrNull?.firstOrNull ?? e.friendly;
      });
    }
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('The changes to the fields are not saved.'),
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
    if (discard == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_changed || _busy,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _leave();
    },
    child: Scaffold(
      floatingActionButton: _canEdit
          ? FloatingActionButton.extended(
              backgroundColor: Adm.navy,
              foregroundColor: Colors.white,
              onPressed: () => _edit(null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add field'),
            )
          : null,
      bottomNavigationBar: _canEdit
          ? AdmBottomBar(
              note: _note,
              child: AdmButton(
                label: 'Save fields',
                busy: _busy,
                onPressed: _changed ? _save : null,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: 'Form fields',
            subtitle: widget.data.roleName,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Expanded(
            child: _fields.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'No extra fields. The staff form asks only the usual '
                        'questions for this role.',
                        textAlign: TextAlign.center,
                        style: AdmText.body(),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                    children: [
                      AdmPanel(
                        divided: true,
                        children: [
                          for (final f in _fields)
                            AdmRow(
                              icon: Icons.short_text_rounded,
                              title: f.label,
                              subtitle: RoleFieldDef.types[f.type] ?? f.type,
                              footer: f.required
                                  ? const Wrap(
                                      children: [
                                        AdmBadge(
                                          'Required',
                                          tone: AdmTone.info,
                                        ),
                                      ],
                                    )
                                  : null,
                              trailing: _canEdit
                                  ? IconButton(
                                      tooltip: 'Remove field',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Adm.bad,
                                      ),
                                      onPressed: () => _remove(f),
                                    )
                                  : null,
                              onTap: _canEdit ? () => _edit(f) : null,
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
}

/// Add or change one field.
class _Editor extends StatefulWidget {
  const _Editor({this.field});
  final RoleFieldDef? field;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final RoleFieldDef _f = widget.field ?? RoleFieldDef(key: '', label: '');
  late final _label = TextEditingController(text: _f.label);
  late final _hint = TextEditingController(text: _f.placeholder);
  late final _options = TextEditingController(text: _f.options.join('\n'));
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _hint.dispose();
    _options.dispose();
    super.dispose();
  }

  void _done() {
    final label = _label.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'Please enter the field name.');
      return;
    }
    final opts = [
      for (final o in _options.text.split('\n'))
        if (o.trim().isNotEmpty) o.trim(),
    ];
    if (_f.hasOptions && opts.isEmpty) {
      setState(() => _error = 'Add at least one choice, one per line.');
      return;
    }
    _f
      ..label = label
      ..placeholder = _hint.text.trim()
      ..options = opts;
    Navigator.pop(context, _f);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.field == null ? 'Add a field' : 'Change field',
              style: AdmText.title(),
            ),
            const SizedBox(height: 14),
            AdmInput(
              label: 'Field name',
              controller: _label,
              errorText: _error != null && _label.text.trim().isEmpty
                  ? _error
                  : null,
              capitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 14),
            AdmLabelled(
              label: 'Kind of answer',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in RoleFieldDef.types.entries)
                    ChoiceChip(
                      label: Text(t.value),
                      selected: _f.type == t.key,
                      onSelected: (_) => setState(() {
                        _f.type = t.key;
                        _error = null;
                      }),
                    ),
                ],
              ),
            ),
            if (_f.hasOptions) ...[
              const SizedBox(height: 14),
              AdmInput(
                label: 'Choices (one per line)',
                controller: _options,
                lines: 4,
                action: TextInputAction.newline,
                errorText: _error != null && _label.text.trim().isNotEmpty
                    ? _error
                    : null,
              ),
            ],
            const SizedBox(height: 14),
            AdmInput(
              label: 'Hint (optional)',
              controller: _hint,
              action: TextInputAction.done,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Required', style: AdmText.body()),
              value: _f.required,
              onChanged: (v) => setState(() => _f.required = v),
            ),
            const SizedBox(height: 8),
            AdmButton(label: 'Done', onPressed: _done),
          ],
        ),
      ),
    ),
  );
}
