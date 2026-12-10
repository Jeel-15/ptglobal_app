import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_categories_data.dart';

/// The website's Add / Edit contest category window. A role that may not edit
/// sees the category read-only. Grades are picked for School / Both and degree
/// levels for College / Both, as on the website.
class ContestCategoryFormScreen extends ConsumerWidget {
  const ContestCategoryFormScreen({
    super.key,
    this.category,
    required this.can,
  });
  final Map<String, dynamic>? category;
  final CategoryCan can;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = asInt(category?['id']);
    final opts = ref.watch(categoryOptionsProvider);
    final detail = id == null ? null : ref.watch(categoryDetailProvider(id));
    Widget wait(Widget body) => Scaffold(
      appBar: AppBar(
        title: Text(id == null ? 'Add contest category' : 'Contest category'),
      ),
      body: body,
    );
    final failed = opts.hasError || (detail?.hasError ?? false);
    if (failed) {
      return wait(
        Center(
          child: TextButton(
            onPressed: () {
              ref.invalidate(categoryOptionsProvider);
              if (id != null) ref.invalidate(categoryDetailProvider(id));
            },
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      );
    }
    if (!opts.hasValue || (detail != null && !detail.hasValue)) {
      return wait(
        const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      );
    }
    return _Form(saved: detail?.value, can: can, options: opts.value!);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.saved, required this.can, required this.options});
  final Map<String, dynamic>? saved;
  final CategoryCan can;
  final CategoryOptions options;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _c = widget.saved ?? const {};
  late final Map<String, TextEditingController> _t = {
    'name': TextEditingController(text: asStr(_c['name']) ?? ''),
    'code': TextEditingController(text: asStr(_c['code']) ?? ''),
    'sequence': TextEditingController(
      text: _c['sequence'] == null ? '' : '${_c['sequence']}',
    ),
  };
  late String? _audience = asStr(_c['audience']);
  late final Set<int> _grades = {
    for (final v in (_c['grade_ids'] as List? ?? const [])) ?asInt(v),
  };
  // One entry per UG / PG; picked if any of its university rows was saved.
  late final Set<int> _levels = {
    for (final o in widget.options.degreeLevels)
      if ((o['member_ids'] as List? ?? [o['id']]).any(
        (m) => (_c['degree_level_ids'] as List? ?? const []).contains(m),
      ))
        ?asInt(o['id']),
  };
  late bool _active = widget.saved == null || asInt(_c['status']) == 1;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.saved != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_c['id']);
  bool get _school => _audience == 'school' || _audience == 'both';
  bool get _college => _audience == 'college' || _audience == 'both';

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

  Future<void> _pickAudience() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Audience', style: AdmText.title())),
            for (final o in widget.options.audiences)
              ListTile(
                title: Text('${o['label']}'),
                trailing: _audience == o['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => _audience = v);
  }

  Future<void> _pickMany(
    String title,
    List<Map<String, dynamic>> all,
    Set<int> chosen,
  ) async {
    FocusScope.of(context).unfocus();
    final now = {...chosen};
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(title, style: AdmText.title()),
                  trailing: TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Done'),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final o in all)
                        CheckboxListTile(
                          value: now.contains(asInt(o['id'])),
                          title: Text('${o['label']}'),
                          onChanged: (v) => set(() {
                            final id = asInt(o['id'])!;
                            v == true ? now.add(id) : now.remove(id);
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (done == true && mounted) {
      _change(() {
        chosen
          ..clear()
          ..addAll(now);
      });
    }
  }

  String _summary(List<Map<String, dynamic>> all, Set<int> chosen) {
    final names = [
      for (final o in all)
        if (chosen.contains(asInt(o['id']))) '${o['label']}',
    ];
    if (names.isEmpty) return '';
    return names.length <= 2
        ? names.join(', ')
        : '${names.take(2).join(', ')} +${names.length - 2}';
  }

  String? _check() {
    if (_t['name']!.text.trim().isEmpty) return 'Please enter category name.';
    if (_t['code']!.text.trim().isEmpty) return 'Please enter code.';
    if (_audience == null) return 'Please select audience.';
    if (_school && _grades.isEmpty) {
      return 'Please select at least one grade from Grade master.';
    }
    if (_college && _levels.isEmpty) {
      return 'Please select at least one degree level.';
    }
    final seq = int.tryParse(_t['sequence']!.text.trim());
    if (seq == null || seq < 1 || seq > 999) {
      return 'Sequence must be 1 to 999.';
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
      final m = await ref.read(contestCategoriesRepoProvider).save(_id, {
        'name': _t['name']!.text.trim(),
        'code': _t['code']!.text.trim().toUpperCase(),
        'audience': _audience,
        'grade_ids': _school ? _grades.toList() : <int>[],
        'degree_level_ids': _college ? _levels.toList() : <int>[],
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
        title: const Text('Delete this contest category?'),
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
      final m = await ref.read(contestCategoriesRepoProvider).delete(_id!);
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
    TextInputType? keyboard,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _t[f]!,
    keyboard: keyboard,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    final audienceWord = o.audiences
        .where((a) => a['key'] == _audience)
        .map((a) => '${a['label']}')
        .firstOrNull;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: _writable
            ? AdmBottomBar(
                note: _note,
                child: AdmButton(
                  label: _edit ? 'Save changes' : 'Save contest category',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit
                  ? (_writable ? 'Edit contest category' : 'Contest category')
                  : 'Add contest category',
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
                        _input(
                          'name',
                          'Category name',
                          cap: TextCapitalization.words,
                        ),
                        _input(
                          'code',
                          'Code',
                          cap: TextCapitalization.characters,
                        ),
                        AdmSelect(
                          label: 'Audience',
                          value: audienceWord,
                          errorText: _error('audience'),
                          onTap: _writable ? _pickAudience : null,
                        ),
                        if (_school)
                          AdmSelect(
                            label: 'Grades',
                            value: _summary(o.grades, _grades),
                            errorText: _error('grade_ids'),
                            onTap: _writable
                                ? () => _pickMany('Grades', o.grades, _grades)
                                : null,
                          ),
                        if (_college)
                          AdmSelect(
                            label: 'Degree levels',
                            value: _summary(o.degreeLevels, _levels),
                            errorText: _error('degree_level_ids'),
                            onTap: _writable
                                ? () => _pickMany(
                                    'Degree levels',
                                    o.degreeLevels,
                                    _levels,
                                  )
                                : null,
                          ),
                        _input(
                          'sequence',
                          'Sequence',
                          keyboard: TextInputType.number,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Active', style: AdmText.body()),
                          subtitle: Text(
                            'An inactive category cannot be used on a contest.',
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
                        label: 'Delete contest category',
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
}
