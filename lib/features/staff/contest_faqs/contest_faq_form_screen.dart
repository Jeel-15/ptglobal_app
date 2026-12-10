import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_faqs_data.dart';

/// The website's Add / Edit FAQ window. Add takes a contest type and one or
/// more question / answer pairs ("+ Add question"); Edit changes one FAQ.
/// A role that may not edit sees the FAQ read-only.
class ContestFaqFormScreen extends ConsumerStatefulWidget {
  const ContestFaqFormScreen({
    super.key,
    this.faq,
    required this.can,
    required this.types,
  });
  final Map<String, dynamic>? faq;
  final FaqCan can;
  final List<Map<String, dynamic>> types;

  @override
  ConsumerState<ContestFaqFormScreen> createState() => _FormState();
}

class _Pair {
  _Pair([String q = '', String a = ''])
    : question = TextEditingController(text: q),
      answer = TextEditingController(text: a);
  final TextEditingController question;
  final TextEditingController answer;
  void dispose() {
    question.dispose();
    answer.dispose();
  }
}

class _FormState extends ConsumerState<ContestFaqFormScreen> {
  late final Map<String, dynamic> _f = widget.faq ?? const {};
  late final List<_Pair> _pairs = [
    _Pair(asStr(_f['question']) ?? '', asStr(_f['answer']) ?? ''),
  ];
  late String? _type = asStr(_f['type']);
  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.faq != null;
  bool get _writable => _edit ? widget.can.edit : widget.can.add;
  int? get _id => asInt(_f['id']);

  @override
  void dispose() {
    for (final p in _pairs) {
      p.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  // The server names a pair's field `faqs.0.question`; on Edit it is `question`.
  String? _error(String field, [int i = 0]) =>
      (_errors['faqs.$i.$field'] ?? _errors[field])?.first;

  Future<void> _pickType() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Contest type', style: AdmText.title())),
            for (final o in widget.types)
              ListTile(
                title: Text('${o['label']}'),
                trailing: _type == o['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) {
      _change(() {
        _type = v;
        _errors.remove('type');
      });
    }
  }

  String? _check() {
    if (_type == null) return 'Please select the contest type.';
    for (final p in _pairs) {
      final q = p.question.text.trim();
      final a = p.answer.text.trim();
      if (q.isEmpty) return 'Please enter the question.';
      if (q.length > 255) return 'The question may be 255 characters at most.';
      if (a.isEmpty) return 'Please enter the answer.';
      if (a.length > 3000) return 'The answer may be 3000 characters at most.';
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
      final repo = ref.read(contestFaqsRepoProvider);
      final m = _edit
          ? await repo.update(_id!, {
              'type': _type,
              'question': _pairs.first.question.text.trim(),
              'answer': _pairs.first.answer.text.trim(),
            })
          : await repo.add(_type!, [
              for (final p in _pairs)
                {
                  'question': p.question.text.trim(),
                  'answer': p.answer.text.trim(),
                },
            ]);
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
        title: const Text('Delete this FAQ?'),
        content: Text('${_f['question']}'),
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
      final m = await ref.read(contestFaqsRepoProvider).delete(_id!);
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

  Widget _pair(int i) {
    final p = _pairs[i];
    final many = _pairs.length > 1;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AdmPanel(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
        children: [
          if (many)
            Row(
              children: [
                Expanded(
                  child: Text('Question ${i + 1}', style: AdmText.title()),
                ),
                if (_writable)
                  IconButton(
                    tooltip: 'Remove question ${i + 1}',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () =>
                        _change(() => _pairs.removeAt(i).dispose()),
                  ),
              ],
            ),
          AdmInput(
            label: 'Question',
            controller: p.question,
            enabled: _writable,
            lines: 2,
            capitalization: TextCapitalization.sentences,
            errorText: _error('question', i),
            onChanged: (_) => _change(() => _errors.clear()),
          ),
          AdmInput(
            label: 'Answer',
            controller: p.answer,
            enabled: _writable,
            lines: 5,
            capitalization: TextCapitalization.sentences,
            errorText: _error('answer', i),
            onChanged: (_) => _change(() => _errors.clear()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typeWord = widget.types
        .where((t) => t['key'] == _type)
        .map((t) => '${t['label']}')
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
                  label: _edit ? 'Save changes' : 'Save FAQ',
                  busy: _busy,
                  onPressed: _save,
                ),
              )
            : null,
        body: Column(
          children: [
            AdmHero(
              title: _edit ? (_writable ? 'Edit FAQ' : 'FAQ') : 'Add FAQ',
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
                          label: 'Contest type',
                          value: typeWord,
                          errorText: _error('type'),
                          onTap: _writable ? _pickType : null,
                        ),
                      ],
                    ),
                    for (var i = 0; i < _pairs.length; i++) _pair(i),
                    if (!_edit && _writable) ...[
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add question'),
                          onPressed: () => _change(() => _pairs.add(_Pair())),
                        ),
                      ),
                    ],
                    if (_edit && widget.can.delete) ...[
                      const SizedBox(height: 20),
                      AdmButton(
                        label: 'Delete FAQ',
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
