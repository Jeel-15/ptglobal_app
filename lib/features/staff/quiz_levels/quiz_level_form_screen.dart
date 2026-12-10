import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'quiz_levels_data.dart';

/// The website's Add / Edit quiz level window. A role that may not edit sees
/// the level read-only.
class QuizLevelFormScreen extends ConsumerStatefulWidget {
  const QuizLevelFormScreen({
    super.key,
    this.level,
    required this.can,
    required this.certificates,
    required this.scopes,
  });
  final Map<String, dynamic>? level;
  final LevelCan can;
  final List<Map<String, dynamic>> certificates;
  final List<Map<String, dynamic>> scopes;

  @override
  ConsumerState<QuizLevelFormScreen> createState() => _FormState();
}

class _FormState extends ConsumerState<QuizLevelFormScreen> {
  late final Map<String, dynamic> _l = widget.level ?? const {};
  late final Map<String, TextEditingController> _c = {
    'name': TextEditingController(text: asStr(_l['name']) ?? ''),
    'code': TextEditingController(text: asStr(_l['code']) ?? ''),
    'sequence': TextEditingController(
      text: _l['sequence'] == null ? '' : '${_l['sequence']}',
    ),
    'pass_percent': TextEditingController(
      text: _l['pass_percent'] == null ? '' : _num(_l['pass_percent']),
    ),
    'top_n': TextEditingController(
      text: _l['top_n'] == null ? '' : '${_l['top_n']}',
    ),
  };
  late String? _certificate = asStr(_l['certificate']);
  late String? _scope = asStr(_l['top_n_scope']);
  late bool _active = widget.level == null || asInt(_l['status']) == 1;
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.level != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_l['id']);

  static String _num(Object? v) {
    final n = (v as num?)?.toDouble() ?? 0;
    return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
  }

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

  Future<void> _pick(
    String title,
    List<Map<String, dynamic>> opts,
    String? cur,
    void Function(String?) set, {
    bool clear = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title, style: AdmText.title())),
            if (clear)
              ListTile(
                title: const Text('None'),
                onTap: () => Navigator.pop(c, ''),
              ),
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
    if (v != null && mounted) _change(() => set(v.isEmpty ? null : v));
  }

  String? _check() {
    if (_c['name']!.text.trim().isEmpty) {
      return 'Please enter the level name.';
    }
    if (_c['code']!.text.trim().isEmpty) {
      return 'Please enter the code.';
    }
    final seq = int.tryParse(_c['sequence']!.text.trim());
    if (seq == null || seq < 1) {
      return 'Please enter the sequence (1 or more).';
    }
    final pass = double.tryParse(_c['pass_percent']!.text.trim());
    if (pass == null || pass < 0 || pass > 100) {
      return 'Pass % must be 0 to 100.';
    }
    if (_certificate == null) {
      return 'Please select the certificate type.';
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
    final topN = _c['top_n']!.text.trim();
    setState(() {
      _busy = true;
      _errors = {};
      _note = null;
    });
    try {
      final m = await ref.read(quizLevelsRepoProvider).save(_id, {
        'name': _c['name']!.text.trim(),
        'code': _c['code']!.text.trim().toUpperCase(),
        'sequence': int.parse(_c['sequence']!.text.trim()),
        'pass_percent': double.parse(_c['pass_percent']!.text.trim()),
        'certificate': _certificate,
        'top_n': topN.isEmpty ? null : int.tryParse(topN),
        'top_n_scope': topN.isEmpty ? null : _scope,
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
        title: const Text('Delete this quiz level?'),
        content: Text('${_l['name']} is removed from the list.'),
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
      final m = await ref.read(quizLevelsRepoProvider).delete(_id!);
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
    controller: _c[f]!,
    keyboard: keyboard,
    capitalization: cap,
    enabled: _writable,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  @override
  Widget build(BuildContext context) {
    final topN = _c['top_n']!.text.trim().isNotEmpty;
    String? word(List<Map<String, dynamic>> l, String? k) =>
        l.where((o) => o['key'] == k).map((o) => '${o['label']}').firstOrNull ??
        k;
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
                  label: _edit ? 'Save changes' : 'Save quiz level',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit
                  ? (_writable ? 'Edit quiz level' : 'Quiz level')
                  : 'Add quiz level',
              subtitle: _edit ? asStr(_l['name']) : null,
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
                          'Level name',
                          cap: TextCapitalization.words,
                        ),
                        _input(
                          'code',
                          'Code',
                          cap: TextCapitalization.characters,
                        ),
                        _input(
                          'sequence',
                          'Sequence',
                          keyboard: TextInputType.number,
                        ),
                        _input(
                          'pass_percent',
                          'Pass %',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        AdmSelect(
                          label: 'Certificate',
                          value: word(widget.certificates, _certificate),
                          errorText: _error('certificate'),
                          onTap: _writable
                              ? () => _pick(
                                  'Certificate',
                                  widget.certificates,
                                  _certificate,
                                  (v) => _certificate = v,
                                )
                              : null,
                        ),
                        _input(
                          'top_n',
                          'Top N (optional)',
                          keyboard: TextInputType.number,
                        ),
                        if (topN)
                          AdmSelect(
                            label: 'Top N scope',
                            value: word(widget.scopes, _scope),
                            errorText: _error('top_n_scope'),
                            onTap: _writable
                                ? () => _pick(
                                    'Top N scope',
                                    widget.scopes,
                                    _scope,
                                    (v) => _scope = v,
                                    clear: true,
                                  )
                                : null,
                          ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Active', style: AdmText.body()),
                          subtitle: Text(
                            'An inactive level cannot be used on a contest.',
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
                        label: 'Delete quiz level',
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
