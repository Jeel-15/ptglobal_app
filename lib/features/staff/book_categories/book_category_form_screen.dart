import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'book_categories_data.dart';

/// The website's Add / Edit book category window. A role that may not edit
/// sees the category read-only.
class BookCategoryFormScreen extends ConsumerStatefulWidget {
  const BookCategoryFormScreen({super.key, this.category, required this.can});
  final Map<String, dynamic>? category;
  final BookCategoryCan can;

  @override
  ConsumerState<BookCategoryFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<BookCategoryFormScreen> {
  late final Map<String, dynamic> _c = widget.category ?? const {};
  late final Map<String, TextEditingController> _t = {
    'name': TextEditingController(text: asStr(_c['name']) ?? ''),
    'slug': TextEditingController(text: asStr(_c['slug']) ?? ''),
    'code': TextEditingController(text: asStr(_c['code']) ?? ''),
    'description': TextEditingController(text: asStr(_c['description']) ?? ''),
    'sequence': TextEditingController(
      text: _c['sequence'] == null ? '' : '${_c['sequence']}',
    ),
  };
  late bool _active = widget.category == null || asInt(_c['status']) == 1;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.category != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_c['id']);

  @override
  void dispose() {
    for (final c in _t.values) {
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

  String? _check() {
    if (_t['name']!.text.trim().isEmpty) {
      return 'Please enter the category name.';
    }
    final seq = int.tryParse(_t['sequence']!.text.trim());
    if (seq == null || seq < 0 || seq > 9999) {
      return 'Sequence must be 0 to 9999.';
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
      final m = await ref.read(bookCategoriesRepoProvider).save(_id, {
        'name': _t['name']!.text.trim(),
        'slug': _t['slug']!.text.trim(),
        'code': _t['code']!.text.trim(),
        'description': _t['description']!.text.trim(),
        'sequence': int.parse(_t['sequence']!.text.trim()),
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
        title: const Text('Delete this book category?'),
        content: Text('${_c['name']} is removed from the list.'),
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
      final m = await ref.read(bookCategoriesRepoProvider).delete(_id!);
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      nav.pop(true);
    } on ApiException catch (e) {
      // e.g. books still use this category.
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
    controller: _t[f]!,
    lines: lines,
    keyboard: keyboard,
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
                label: _edit ? 'Save changes' : 'Save book category',
                busy: _busy,
                onPressed: _save,
              ),
            )
          : null,
      body: Column(
        children: [
          AdmHero(
            title: _edit
                ? (_writable ? 'Edit book category' : 'Book category')
                : 'Add book category',
            subtitle: _edit ? asStr(_c['name']) : null,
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
                      _input('slug', 'Slug (optional)'),
                      _input('code', 'Code (optional)'),
                      _input(
                        'description',
                        'Description (optional)',
                        lines: 3,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'sequence',
                        'Sequence',
                        keyboard: TextInputType.number,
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
                      label: 'Delete book category',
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
