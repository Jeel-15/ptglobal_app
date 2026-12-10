import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'assessments_data.dart';

/// The website's Add / Edit assessment window: type, title, code, board /
/// class / subject / medium, book, test number, time, pass mark, how attempts
/// are scored, certificate template and instructions. Pops with the id so a
/// new assessment can open its Manage page, as on the website.
class AssessmentFormScreen extends ConsumerWidget {
  const AssessmentFormScreen({super.key, this.id});
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(assessmentOptionsProvider);
    final one = id == null
        ? const AsyncData<Map<String, dynamic>>(<String, dynamic>{})
        : ref.watch(assessmentProvider(id!));
    Widget wait(Widget child) => Scaffold(
      appBar: AppBar(title: const Text('Assessment')),
      body: child,
    );
    if (options.hasError || one.hasError) {
      return wait(
        Center(
          child: TextButton(
            onPressed: () {
              ref.invalidate(assessmentOptionsProvider);
              if (id != null) ref.invalidate(assessmentProvider(id!));
            },
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      );
    }
    final o = options.value;
    final a = one.value;
    if (o == null || a == null) {
      return wait(
        const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      );
    }
    return _Form(id: id, assessment: a, options: o);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({
    required this.id,
    required this.assessment,
    required this.options,
  });
  final int? id;
  final Map<String, dynamic> assessment;
  final AssessmentOptions options;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final Map<String, dynamic> _a = widget.assessment;
  late final Map<String, TextEditingController> _c = {
    'title': TextEditingController(text: asStr(_a['title']) ?? ''),
    'code': TextEditingController(text: asStr(_a['code']) ?? ''),
    'duration_minutes': TextEditingController(
      text: asInt(_a['duration_minutes'])?.toString() ?? '',
    ),
    'pass_percentage': TextEditingController(
      text: _a['pass_percentage'] == null ? '' : '${_a['pass_percentage']}',
    ),
    'instructions': TextEditingController(
      text: asStr(_a['instructions']) ?? '',
    ),
  };
  late int? _typeId = asInt(_a['assessment_type_id']);
  late int? _sequence = asInt(_a['sequence_no']);
  late String _strategy =
      asStr(_a['scoring_strategy']) ?? widget.options.defaultStrategy;
  late int? _bookId = asInt(_a['book_id']);
  late int? _templateId = asInt(_a['certificate_template_id']);

  /// The one list value each picker holds.
  late final Map<String, Opt?> _sel = {
    for (final k in const ['board', 'grade', 'subject', 'medium'])
      k: asInt(_a['${k}_id']) == null
          ? null
          : Opt(asInt(_a['${k}_id'])!, asStr(_a['${k}_name']) ?? ''),
  };

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.id != null;

  Map<String, dynamic>? get _type =>
      widget.options.types.where((t) => asInt(t['id']) == _typeId).firstOrNull;
  int? get _maxSequence => asInt(_type?['max_sequence']);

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

  Future<List<Opt>> _masters(
    String path,
    Map<String, dynamic> query,
    String q,
  ) async {
    final list = await ref.read(profileRepoProvider).options(path, {
      ...query,
      if (q.isNotEmpty) 'q': q,
    });
    return list;
  }

  Future<void> _pickMaster(
    String key,
    String title,
    String path,
    Map<String, dynamic> query,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: true,
        selectedId: _sel[key]?.id,
        load: (q) => _masters(path, query, q),
      ),
    );
    if (o == null || !mounted) return;
    _change(() {
      if (_sel[key]?.id != o.id && key == 'board') {
        // What hangs under a board is no longer valid.
        _sel['grade'] = null;
        _sel['subject'] = null;
        _sel['medium'] = null;
      }
      _sel[key] = o;
      _errors.remove('${key}_id');
    });
  }

  Widget _master(
    String key,
    String label,
    String path,
    Map<String, dynamic> query, {
    bool ready = true,
  }) => AdmSelect(
    label: label,
    value: _sel[key]?.text,
    waiting: 'Select the board first',
    errorText: _error('${key}_id'),
    onTap: ready ? () => _pickMaster(key, label, path, query) : null,
  );

  /// A short list sent by the server (types, strategies, books, templates).
  Future<void> _pickFrom(
    String title,
    List<(int?, String)> items,
    int? current,
    void Function(int?) set, {
    bool clear = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<(int?,)>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(title, style: AdmText.title())),
              if (clear)
                ListTile(
                  title: const Text('None'),
                  trailing: current == null
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(c, (null,)),
                ),
              for (final i in items)
                ListTile(
                  title: Text(i.$2),
                  trailing: current == i.$1
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(c, (i.$1,)),
                ),
            ],
          ),
        ),
      ),
    );
    if (v != null && mounted) _change(() => set(v.$1));
  }

  String? _check() {
    if (_typeId == null) return 'Select an assessment type.';
    if (_text('title').isEmpty) return 'Please enter the title.';
    if (_sel['board'] == null) return 'Choose the board.';
    if (_sel['grade'] == null) return 'Choose the class.';
    if (_sel['subject'] == null) return 'Choose the subject.';
    final d = int.tryParse(_text('duration_minutes'));
    if (_text('duration_minutes').isNotEmpty &&
        (d == null || d < 1 || d > 1440)) {
      return 'Time must be from 1 to 1440 minutes.';
    }
    final p = double.tryParse(_text('pass_percentage'));
    if (_text('pass_percentage').isNotEmpty &&
        (p == null || p < 0 || p > 100)) {
      return 'Pass mark must be from 0 to 100.';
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
      final (id, message) = await ref
          .read(assessmentsRepoProvider)
          .save(widget.id, {
            'assessment_type_id': _typeId,
            'title': _text('title'),
            'code': _text('code'),
            'board_id': _sel['board']!.id,
            'grade_id': _sel['grade']!.id,
            'subject_id': _sel['subject']!.id,
            'medium_id': _sel['medium']?.id,
            'book_id': _bookId,
            'sequence_no': _maxSequence == null ? null : _sequence,
            'duration_minutes': _text('duration_minutes'),
            'pass_percentage': _text('pass_percentage'),
            'scoring_strategy': _strategy,
            'certificate_template_id': _templateId,
            'instructions': _text('instructions'),
          });
      if (!mounted) return;
      ref.invalidate(assessmentProvider);
      ref.invalidate(assessmentManageProvider);
      showToast(context, message);
      setState(() => _dirty = false);
      Navigator.of(context).pop(_edit ? null : id);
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
    int? digits,
    TextInputType? keyboard,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[f]!,
    lines: lines,
    digits: digits,
    keyboard: keyboard,
    capitalization: cap,
    errorText: _error(f),
    onChanged: (_) => _change(() => _errors.remove(f)),
  );

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: AdmPanel(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          children: [
            Row(
              children: [
                AdmIconTile(icon, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: AdmText.title()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    final board = _sel['board']?.id;
    final strategyWord = o.strategies
        .where((s) => s['key'] == _strategy)
        .map((s) => '${s['label']}')
        .firstOrNull;
    final bookWord = o.books
        .where((b) => asInt(b['id']) == _bookId)
        .map((b) => '${b['title']}')
        .firstOrNull;
    final templateWord = o.templates
        .where((t) => asInt(t['id']) == _templateId)
        .map((t) => '${t['name']}')
        .firstOrNull;
    final maxSeq = _maxSequence;
    final maxCh = asInt(_type?['max_chapters']);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: _edit ? 'Save changes' : 'Save assessment',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: _edit ? 'Edit assessment' : 'Add assessment',
              subtitle: _edit ? asStr(_a['title']) : null,
              leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              bottom: 14,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _section('Assessment', Icons.fact_check_rounded, [
                      AdmSelect(
                        label: 'Type',
                        value: asStr(_type?['name']),
                        errorText: _error('assessment_type_id'),
                        onTap: () => _pickFrom(
                          'Type',
                          [
                            for (final t in o.types)
                              (asInt(t['id']), '${t['name']}'),
                          ],
                          _typeId,
                          (v) {
                            _typeId = v;
                            _sequence = null;
                            _errors.remove('assessment_type_id');
                          },
                        ),
                      ),
                      if (_type != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            maxCh == null
                                ? 'Any number of chapters.'
                                : 'Up to $maxCh chapter${maxCh == 1 ? '' : 's'}.',
                            style: AdmText.small(),
                          ),
                        ),
                      if (maxSeq != null)
                        AdmSelect(
                          label: 'Test no.',
                          value: _sequence == null ? null : '$_sequence',
                          errorText: _error('sequence_no'),
                          onTap: () => _pickFrom(
                            'Test no.',
                            [for (var i = 1; i <= maxSeq; i++) (i, '$i')],
                            _sequence,
                            (v) {
                              _sequence = v;
                              _errors.remove('sequence_no');
                            },
                            clear: true,
                          ),
                        ),
                      _input('title', 'Title', cap: TextCapitalization.words),
                      _input('code', 'Code (optional)'),
                    ]),
                    _section('Class and subject', Icons.school_rounded, [
                      _master('board', 'Board', 'boards', const {}),
                      _master('grade', 'Class', 'grades', {
                        'board_id': board,
                      }, ready: board != null),
                      _master('subject', 'Subject', 'subjects', {
                        'board_id': board,
                      }, ready: board != null),
                      _master('medium', 'Medium (optional)', 'mediums', {
                        'board_id': board,
                      }, ready: board != null),
                      AdmSelect(
                        label: 'Book (optional)',
                        value: bookWord,
                        errorText: _error('book_id'),
                        onTap: () => _pickFrom(
                          'Book',
                          [
                            for (final b in o.books)
                              (asInt(b['id']), '${b['title']}'),
                          ],
                          _bookId,
                          (v) => _bookId = v,
                          clear: true,
                        ),
                      ),
                    ]),
                    _section('Test settings', Icons.timer_rounded, [
                      _input(
                        'duration_minutes',
                        'Time in minutes (optional)',
                        digits: 4,
                      ),
                      _input(
                        'pass_percentage',
                        'Pass mark % (optional)',
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      AdmSelect(
                        label: 'How attempts are scored',
                        value: strategyWord,
                        errorText: _error('scoring_strategy'),
                        onTap: () => _pickStrategy(),
                      ),
                      AdmSelect(
                        label: 'Certificate template (optional)',
                        value: templateWord,
                        errorText: _error('certificate_template_id'),
                        onTap: () => _pickFrom(
                          'Certificate template',
                          [
                            for (final t in o.templates)
                              (asInt(t['id']), '${t['name']}'),
                          ],
                          _templateId,
                          (v) => _templateId = v,
                          clear: true,
                        ),
                      ),
                      _input(
                        'instructions',
                        'Instructions (optional)',
                        lines: 4,
                        cap: TextCapitalization.sentences,
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickStrategy() async {
    FocusScope.of(context).unfocus();
    final strategies = widget.options.strategies;
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('How attempts are scored', style: AdmText.title()),
            ),
            for (final s in strategies)
              ListTile(
                title: Text('${s['label']}'),
                trailing: _strategy == s['key']
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${s['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v != null && mounted) _change(() => _strategy = v);
  }
}
