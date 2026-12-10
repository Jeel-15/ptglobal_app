import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessment_types_data.dart';

/// The website's Add / Edit assessment type window. A type that assessments
/// use cannot be deleted (the website says so, and so does the app).
class AssessmentTypeFormScreen extends ConsumerStatefulWidget {
  const AssessmentTypeFormScreen({super.key, this.type, required this.can});
  final Map<String, dynamic>? type;
  final TypeCan can;

  @override
  ConsumerState<AssessmentTypeFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<AssessmentTypeFormScreen> {
  late final Map<String, dynamic> _t = widget.type ?? const {};
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: asStr(_t['name']) ?? ''),
    'code': TextEditingController(text: asStr(_t['code']) ?? ''),
    'max_chapters': TextEditingController(
      text: asInt(_t['max_chapters'])?.toString() ?? '',
    ),
    'max_sequence': TextEditingController(
      text: asInt(_t['max_sequence'])?.toString() ?? '',
    ),
    'sort_order': TextEditingController(
      text: '${asInt(_t['sort_order']) ?? 0}',
    ),
  };
  late bool _active = widget.type == null || asInt(_t['status']) == 1;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.type != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_t['id']);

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

  String? _check() {
    if (_text('name').isEmpty) return 'Please enter the name.';
    if (_text('code').isEmpty) return 'Please enter the code.';
    final mc = int.tryParse(_text('max_chapters'));
    if (_text('max_chapters').isNotEmpty && (mc == null || mc < 1 || mc > 50)) {
      return 'Chapter cap must be from 1 to 50, or empty for no cap.';
    }
    final ms = int.tryParse(_text('max_sequence'));
    if (_text('max_sequence').isNotEmpty && (ms == null || ms < 1 || ms > 20)) {
      return 'Highest test number must be from 1 to 20, or empty.';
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
      final m = await ref.read(assessmentTypesRepoProvider).save(_id, {
        'name': _text('name'),
        'code': _text('code'),
        'max_chapters': _text('max_chapters'),
        'max_sequence': _text('max_sequence'),
        'sort_order': _text('sort_order').isEmpty ? '0' : _text('sort_order'),
        'status': _active ? 1 : 0,
      });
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
        title: const Text('Delete this assessment type?'),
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
      final m = await ref.read(assessmentTypesRepoProvider).delete(_id!);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      // e.g. assessments are using it.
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
    int? digits,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    keyboard: digits == null ? null : TextInputType.number,
    digits: digits,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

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
                label: _edit ? 'Save changes' : 'Save assessment type',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable ? 'Edit assessment type' : 'Assessment type')
                : 'Add assessment type',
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
                      _input('code', 'Code'),
                      _input(
                        'max_chapters',
                        'Chapter cap (empty = no cap)',
                        digits: 2,
                      ),
                      _input(
                        'max_sequence',
                        'Highest test number (empty = not numbered)',
                        digits: 2,
                      ),
                      _input('sort_order', 'Order', digits: 4),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Active', style: AdmText.body()),
                        subtitle: Text(
                          'Only active types can be chosen for a new assessment.',
                          style: AdmText.small(),
                        ),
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
                      label: 'Delete assessment type',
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
