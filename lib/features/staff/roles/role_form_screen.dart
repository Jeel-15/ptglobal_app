import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../staff/staff_data.dart' show ConsoleCampus;
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'roles_data.dart';

/// Add a role to a campus, or edit one. Permissions and form fields are set
/// afterwards on the role's own page, as the website does.
class RoleFormScreen extends ConsumerStatefulWidget {
  const RoleFormScreen({super.key, this.campus, this.role})
    : assert(campus != null || role != null);

  /// Adding: the campus the role is for.
  final ConsoleCampus? campus;

  /// Editing: the role.
  final CampusRole? role;

  @override
  ConsumerState<RoleFormScreen> createState() => _RoleFormState();
}

class _RoleFormState extends ConsumerState<RoleFormScreen> {
  late final _name = TextEditingController(text: widget.role?.name ?? '');
  late final _about = TextEditingController(
    text: widget.role?.description ?? '',
  );
  late bool _active = widget.role?.active ?? true;
  ParentRole? _parent;
  bool _parentSet = false;
  bool _busy = false;
  bool _touched = false;
  String? _note;
  Map<String, List<String>> _errors = {};

  bool get _editing => widget.role != null;

  /// A system role keeps its name, parent and status, as on the website:
  /// only its description can be changed.
  bool get _locked => widget.role?.isSystem ?? false;

  ConsoleCampus get _campus {
    final r = widget.role;
    if (r == null) return widget.campus!;
    return r.scope == 'college'
        ? ConsoleCampus(type: 'college', id: r.collegeId ?? 0, name: r.campus)
        : ConsoleCampus(type: 'school', id: r.schoolId ?? 0, name: r.campus);
  }

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  String? _err(String key) => _errors[key]?.firstOrNull;

  void _changed() => setState(() {
    _touched = true;
    _note = null;
  });

  Future<void> _pickParent() async {
    List<ParentRole> list;
    try {
      list = await ref.read(roleParentsProvider(_campus).future);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
      return;
    }
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showModalBottomSheet<ParentRole>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          children: [
            Text('Under which role?', style: AdmText.title()),
            const SizedBox(height: 8),
            for (final p in list)
              if (p.id != widget.role?.id)
                ListTile(
                  title: Text(p.name),
                  selected: p.id == (_parent?.id ?? widget.role?.parentId),
                  onTap: () => Navigator.pop(context, p),
                ),
          ],
        ),
      ),
    );
    if (picked != null) {
      _parent = picked;
      _parentSet = true;
      _changed();
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty && !_locked) {
      setState(() {
        _errors = {
          'name': ['Please enter the role name.'],
        };
      });
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
      _errors = {};
    });
    final c = _campus;
    final body = <String, dynamic>{
      if (!_locked) 'name': _name.text.trim(),
      'description': _about.text.trim().isEmpty ? null : _about.text.trim(),
      if (!_locked) 'status': _active,
      if (_parentSet && _parent != null) 'parent_id': _parent!.id,
      if (!_editing) ...{
        'scope': c.type,
        if (c.type == 'college') 'college_id': c.id else 'school_id': c.id,
      },
    };
    try {
      final (id, msg) = await ref
          .read(rolesRepoProvider)
          .save(widget.role?.id, body);
      if (!mounted) return;
      showToast(context, msg);
      if (_editing) ref.invalidate(roleDetailProvider(id));
      _touched = false;
      Navigator.of(context).pop(id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errors = e.errors;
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
    if (discard == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_touched || _busy,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _leave();
    },
    child: Scaffold(
      bottomNavigationBar: AdmBottomBar(
        note: _note,
        child: AdmButton(
          label: _editing ? 'Save changes' : 'Add role',
          busy: _busy,
          onPressed: _save,
        ),
      ),
      body: Column(
        children: [
          AdmHero(
            title: _editing ? 'Edit role' : 'Add role',
            subtitle: _campus.name,
            leading: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            bottom: 14,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _panel('Role', Icons.badge_rounded, [
                  AdmInput(
                    label: 'Role name',
                    controller: _name,
                    enabled: !_locked,
                    errorText: _err('name'),
                    capitalization: TextCapitalization.words,
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 14),
                  AdmInput(
                    label: 'Description (optional)',
                    controller: _about,
                    lines: 3,
                    errorText: _err('description'),
                    capitalization: TextCapitalization.sentences,
                    action: TextInputAction.newline,
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 14),
                ]),
                if (!_locked)
                  _panel('Placement', Icons.account_tree_rounded, [
                    AdmSelect(
                      label: 'Under which role',
                      value:
                          _parent?.name ??
                          (_editing
                              ? (widget.role!.parent ??
                                    'Campus admin (default)')
                              : 'Campus admin (default)'),
                      errorText: _err('parent_id'),
                      onTap: _pickParent,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Active', style: AdmText.body()),
                      subtitle: Text(
                        'An inactive role cannot be given to new staff.',
                        style: AdmText.small(),
                      ),
                      value: _active,
                      onChanged: (v) {
                        _active = v;
                        _changed();
                      },
                    ),
                    const SizedBox(height: 8),
                  ]),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _panel(String title, IconData icon, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: AdmPanel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      children: [
        Row(
          children: [
            AdmIconTile(icon, size: 38),
            const SizedBox(width: 10),
            Semantics(header: true, child: Text(title, style: AdmText.title())),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    ),
  );
}
