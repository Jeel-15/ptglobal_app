import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../contests/contest_form_extras.dart' show htmlFromPlain, plainFromHtml;
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'question_bank_data.dart';

class _Option {
  _Option({String text = '', this.correct = false, this.image, this.existing})
    : text = TextEditingController(text: text);
  final TextEditingController text;
  bool correct;

  /// A picked image (new) or the saved one (existing path) for an image option.
  String? image;
  String? existing;
  bool get isImage => image != null || existing != null;
  void dispose() => text.dispose();
}

class _Pair {
  _Pair([String l = '', String r = ''])
    : left = TextEditingController(text: l),
      right = TextEditingController(text: r);
  final TextEditingController left;
  final TextEditingController right;
  void dispose() {
    left.dispose();
    right.dispose();
  }
}

class _Rubric {
  _Rubric([String c = '', String m = '1'])
    : criteria = TextEditingController(text: c),
      max = TextEditingController(text: m);
  final TextEditingController criteria;
  final TextEditingController max;
  void dispose() {
    criteria.dispose();
    max.dispose();
  }
}

class _Translation {
  _Translation({
    this.code,
    this.name,
    String statement = '',
    String explanation = '',
  }) : statement = TextEditingController(text: plainFromHtml(statement)),
       explanation = TextEditingController(text: plainFromHtml(explanation)),
       origStatement = statement,
       origExplanation = explanation;
  String? code;
  String? name;
  final TextEditingController statement;
  final TextEditingController explanation;
  final String origStatement;
  final String origExplanation;
  void dispose() {
    statement.dispose();
    explanation.dispose();
  }
}

/// The website's Add / Edit question page: what is asked, the answer (by type),
/// where it belongs, marks, classification, other languages and curriculum.
class QuestionFormScreen extends ConsumerWidget {
  const QuestionFormScreen({super.key, this.id});
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opts = ref.watch(questionOptionsProvider);
    final saved = id == null ? null : ref.watch(questionDetailProvider(id!));
    Widget wait(Widget c) => Scaffold(
      appBar: AppBar(
        title: Text(id == null ? 'Add question' : 'Edit question'),
      ),
      body: c,
    );
    if (opts.hasError || (saved?.hasError ?? false)) {
      return wait(
        Center(
          child: TextButton(
            onPressed: () {
              ref.invalidate(questionOptionsProvider);
              if (id != null) ref.invalidate(questionDetailProvider(id!));
            },
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      );
    }
    if (!opts.hasValue || (id != null && !saved!.hasValue)) {
      return wait(
        const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      );
    }
    return _Form(id: id, options: opts.requireValue, saved: saved?.value);
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.id, required this.options, required this.saved});
  final int? id;
  final Map<String, dynamic> options;
  final Map<String, dynamic>? saved;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  static const _textKeys = [
    'code',
    'title',
    'statement',
    'marks',
    'negative_marks',
    'passing_marks',
    'time_seconds',
    'suggested_time_seconds',
    'hint_text',
    'video_solution_url',
    'explanation',
    'model_answer',
    'numeric_answer',
    'numeric_tolerance',
    'remarks',
    'learning_outcome',
    'curriculum_board_code',
    'curriculum_nep_outcome',
    'curriculum_competency',
    'curriculum_standard',
    'media_url',
  ];

  late final Map<String, dynamic> _q = asMap(widget.saved?['question']);
  late final Map<String, dynamic> _names = asMap(widget.saved?['names']);
  late final Map<String, TextEditingController> _c = {
    for (final k in _textKeys)
      k: TextEditingController(
        text: k == 'statement' || k == 'explanation'
            ? plainFromHtml(asStr(_q[k]))
            : (_q[k] == null ? (k == 'marks' ? '1' : '') : '${_q[k]}'),
      ),
  };
  // Rich text is sent back untouched unless it was edited.
  late final String _origStatement = asStr(_q['statement']) ?? '';
  late final String _origExplanation = asStr(_q['explanation']) ?? '';

  /// Plain choices (type, track, audience, status, score, skill).
  late final Map<String, String?> _v = {
    'type': asStr(_q['type']),
    'academic_track': asStr(_q['academic_track']) ?? 'school',
    'audience': asStr(_q['audience']) ?? 'both',
    'publish_status': asStr(_q['publish_status']) ?? 'draft',
    'difficulty_score': _q['difficulty_score'] == null
        ? null
        : '${_q['difficulty_score']}',
    'cognitive_skill': asStr(_q['cognitive_skill']),
    'media_source': asStr(asMap(_q['media'])['source']) ?? 'url',
  };

  /// Chosen master rows: key is the field name without `_id`.
  late final Map<String, Opt?> _sel = {
    for (final k in const [
      'board',
      'grade',
      'subject',
      'chapter',
      'topic',
      'sub_topic',
      'medium',
      'university',
      'degree_level',
      'degree',
      'major',
      'semester',
      'bloom_level',
      'difficulty_band',
    ])
      k: _saved(k),
  };

  // A new question starts classified (as on the website); an old one keeps
  // whatever it had, so saving it never forces a band or drops its notes.
  late bool _classify =
      widget.id == null ||
      [
        'difficulty_band_id',
        'bloom_level_id',
        'difficulty_score',
        'cognitive_skill',
        'explanation',
      ].any((k) => _q[k] != null && '${_q[k]}'.isNotEmpty);
  late final List<_Option> _options = [
    for (final o in asMapList(_q['options']))
      _Option(
        text: asStr(o['option_text']) ?? '',
        correct: o['is_correct'] == true,
        existing: (asStr(o['content_type']) == 'image')
            ? asStr(o['image_path'])
            : null,
      ),
  ];
  late final List<TextEditingController> _blanks = [
    for (final b in asMapList(_q['blanks']))
      TextEditingController(text: asStr(b['correct_value']) ?? ''),
  ];
  late final List<_Pair> _pairs = [
    for (final p in asMapList(_q['match_pairs']))
      _Pair(asStr(p['left_text']) ?? '', asStr(p['right_text']) ?? ''),
  ];
  late final List<TextEditingController> _order = [
    for (final i in asMapList(_q['order_items']))
      TextEditingController(text: asStr(i['item_text']) ?? ''),
  ];
  late final List<_Rubric> _rubrics = [
    for (final r in asMapList(_q['rubrics']))
      _Rubric(asStr(r['criteria']) ?? '', '${r['max_marks'] ?? 1}'),
  ];
  late final List<_Translation> _tr = [
    for (final t in asMapList(_q['translations']))
      _Translation(
        code: asStr(t['language']),
        name: asStr(t['language']),
        statement: asStr(t['statement']) ?? '',
        explanation: asStr(t['explanation']) ?? '',
      ),
  ];
  String? _mediaFile;
  late final String? _mediaSaved =
      asStr(asMap(_q['media'])['original_name']) ??
      asStr(asMap(_q['media'])['path']);

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _edit => widget.id != null;
  String get _type => _v['type'] ?? '';
  String get _mode => asStr(asMap(widget.options['modes'])[_type]) ?? 'none';
  String get _track => _v['academic_track'] ?? 'school';
  bool get _school => _track != 'college';

  Opt? _saved(String key) {
    final id = asInt(_q['${key}_id']);
    final name = asStr(_names[key]);
    return id == null ? null : Opt(id, name ?? '#$id');
  }

  @override
  void initState() {
    super.initState();
    if (_options.isEmpty && _type == 'true_false') {
      _trueFalse();
    } else if (_options.isEmpty) {
      _blankOptions();
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final o in _options) {
      o.dispose();
    }
    for (final b in _blanks) {
      b.dispose();
    }
    for (final p in _pairs) {
      p.dispose();
    }
    for (final i in _order) {
      i.dispose();
    }
    for (final r in _rubrics) {
      r.dispose();
    }
    for (final t in _tr) {
      t.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  String? _error(String field) => _errors[field]?.first;

  /// Two empty rows to start an MCQ / MSQ with.
  void _blankOptions() => _options.addAll([_Option(), _Option()]);

  void _trueFalse() {
    for (final o in _options) {
      o.dispose();
    }
    _options
      ..clear()
      ..addAll([_Option(text: 'True', correct: true), _Option(text: 'False')]);
  }

  // ---------- pickers ----------

  Future<void> _pickEnum(
    String key,
    String title,
    List<Map<String, dynamic>> opts, {
    bool clear = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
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
                trailing: _v[key] == '${o['key']}'
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(c, '${o['key']}'),
              ),
          ],
        ),
      ),
    );
    if (v == null || !mounted) return;
    _change(() {
      _v[key] = v.isEmpty ? null : v;
      _errors.remove(key);
      if (key == 'type' && v == 'true_false') {
        _trueFalse();
      } else if (key == 'type' &&
          _options.length == 2 &&
          _options.every(
            (o) => o.text.text == 'True' || o.text.text == 'False',
          )) {
        // Leaving True / False: start from empty rows again.
        for (final o in _options) {
          o.dispose();
        }
        _options.clear();
        _blankOptions();
      } else if (key == 'type' && _options.isEmpty) {
        _blankOptions();
      }
      if (key == 'type' && (v == 'mcq' || v == 'msq')) {
        // MCQ keeps one correct option.
        if (v == 'mcq') {
          var seen = false;
          for (final o in _options) {
            if (o.correct && seen) o.correct = false;
            seen = seen || o.correct;
          }
        }
      }
      if (key == 'academic_track') {
        // The other side's fields are not used; the website drops them too.
        for (final k
            in _school
                ? const [
                    'university',
                    'degree_level',
                    'degree',
                    'major',
                    'semester',
                  ]
                : const [
                    'board',
                    'grade',
                    'subject',
                    'chapter',
                    'topic',
                    'sub_topic',
                    'medium',
                  ]) {
          _sel[k] = null;
        }
      }
    });
  }

  Future<List<Opt>> _load(
    String path,
    Map<String, dynamic> q,
    String text, {
    bool console = false,
  }) async {
    final query = {...q, if (text.isNotEmpty) 'q': text};
    final list = console
        ? await ref.read(questionBankRepoProvider).lookup(path, query)
        : await ref.read(profileRepoProvider).options(path, query);
    final t = text.toLowerCase();
    // Public master lists come whole: search them here.
    return [
      for (final o in list)
        if (console || t.isEmpty || o.text.toLowerCase().contains(t)) o,
    ];
  }

  Future<void> _pickMaster(
    String key,
    String title,
    String path,
    Map<String, dynamic> q, {
    bool console = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: true,
        selectedId: _sel[key]?.id,
        load: (t) => _load(path, q, t, console: console),
      ),
    );
    if (o == null || !mounted) return;
    _change(() {
      if (_sel[key]?.id != o.id) {
        // What hangs under it is no longer valid.
        const kids = {
          'board': [
            'grade',
            'subject',
            'chapter',
            'topic',
            'sub_topic',
            'medium',
          ],
          'subject': ['chapter', 'topic', 'sub_topic'],
          'chapter': ['topic', 'sub_topic'],
          'topic': ['sub_topic'],
          'university': ['degree_level', 'degree', 'major', 'semester'],
          'degree_level': ['degree', 'major', 'semester'],
          'degree': ['major', 'semester'],
          'major': ['semester'],
        };
        for (final k in kids[key] ?? const <String>[]) {
          _sel[k] = null;
        }
      }
      _sel[key] = o;
      _errors.remove('${key}_id');
    });
  }

  Widget _master(
    String key,
    String label,
    String path,
    Map<String, dynamic> q, {
    bool ready = true,
    bool console = false,
    String waiting = 'Select the field above first',
  }) => AdmSelect(
    label: label,
    value: _sel[key]?.text,
    waiting: waiting,
    errorText: _error('${key}_id'),
    onTap: ready
        ? () => _pickMaster(key, label, path, q, console: console)
        : null,
  );

  Widget _enum(
    String key,
    String label,
    String title,
    List<Map<String, dynamic>> opts, {
    bool clear = false,
  }) {
    final cur = opts
        .where((o) => o['key'] == _v[key])
        .map((o) => '${o['label']}')
        .firstOrNull;
    return AdmSelect(
      label: label,
      value: cur,
      errorText: _error(key),
      onTap: () => _pickEnum(key, title, opts, clear: clear),
    );
  }

  // ---------- small building blocks ----------

  Widget _input(
    String field,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
    TextCapitalization cap = TextCapitalization.none,
    String? errorKey,
  }) => AdmInput(
    label: label,
    controller: _c[field]!,
    keyboard: keyboard,
    lines: lines,
    capitalization: cap,
    errorText: _error(errorKey ?? field),
    onChanged: (_) {
      if (!_dirty || _errors.containsKey(errorKey ?? field)) {
        _change(() => _errors.remove(errorKey ?? field));
      }
    },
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

  Widget _addRow(String label, VoidCallback onTap) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.add_rounded),
      label: Text(label),
    ),
  );

  Widget _remove(VoidCallback onTap) => IconButton(
    tooltip: 'Remove',
    icon: const Icon(Icons.delete_outline_rounded, color: Adm.bad),
    onPressed: onTap,
  );

  // ---------- the answer, by type ----------

  List<Widget> _answer() {
    switch (_mode) {
      case 'options':
        return _optionRows();
      case 'blanks':
        return [
          for (var i = 0; i < _blanks.length; i++)
            Row(
              children: [
                Expanded(
                  child: AdmInput(
                    label: 'Blank ${i + 1} answer',
                    controller: _blanks[i],
                    onChanged: (_) => _change(() {}),
                  ),
                ),
                if (_blanks.length > 1)
                  _remove(() => _change(() => _blanks.removeAt(i).dispose())),
              ],
            ),
          _addRow(
            'Add a blank',
            () => _change(() => _blanks.add(TextEditingController())),
          ),
          if (_error('blanks') != null) _err(_error('blanks')!),
        ];
      case 'match':
        return [
          for (var i = 0; i < _pairs.length; i++)
            Column(
              children: [
                AdmInput(
                  label: 'Left ${i + 1}',
                  controller: _pairs[i].left,
                  onChanged: (_) => _change(() {}),
                ),
                AdmInput(
                  label: 'Right ${i + 1}',
                  controller: _pairs[i].right,
                  onChanged: (_) => _change(() {}),
                ),
                if (_pairs.length > 2)
                  Align(
                    alignment: Alignment.centerRight,
                    child: _remove(
                      () => _change(() => _pairs.removeAt(i).dispose()),
                    ),
                  ),
              ],
            ),
          _addRow('Add a pair', () => _change(() => _pairs.add(_Pair()))),
          if (_error('match_pairs') != null) _err(_error('match_pairs')!),
        ];
      case 'ordering':
        return [
          for (var i = 0; i < _order.length; i++)
            Row(
              children: [
                Expanded(
                  child: AdmInput(
                    label: 'Step ${i + 1} (correct order)',
                    controller: _order[i],
                    onChanged: (_) => _change(() {}),
                  ),
                ),
                if (_order.length > 2)
                  _remove(() => _change(() => _order.removeAt(i).dispose())),
              ],
            ),
          _addRow(
            'Add a step',
            () => _change(() => _order.add(TextEditingController())),
          ),
          if (_error('order_items') != null) _err(_error('order_items')!),
        ];
      case 'numeric':
        return [
          _input(
            'numeric_answer',
            'Correct number',
            keyboard: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
          ),
          _input(
            'numeric_tolerance',
            'Allowed difference (optional)',
            keyboard: const TextInputType.numberWithOptions(decimal: true),
          ),
        ];
      case 'text':
        return [..._modelAnswer(), ..._rubricRows()];
      case 'media':
        return [..._mediaRows(), ..._modelAnswer(), ..._rubricRows()];
    }
    return const [];
  }

  Widget _err(String m) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(m, style: AdmText.small(Adm.bad)),
  );

  List<Widget> _optionRows() {
    final multi = _type == 'msq';
    final fixed = _type == 'true_false';
    return [
      for (var i = 0; i < _options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Checkbox(
                value: _options[i].correct,
                shape: multi ? null : const CircleBorder(),
                onChanged: (v) => _change(() {
                  if (!multi) {
                    for (final o in _options) {
                      o.correct = false;
                    }
                  }
                  _options[i].correct = v ?? false;
                }),
              ),
              Expanded(
                child: _options[i].isImage
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            const Icon(Icons.image_rounded, color: Adm.muted),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _options[i].image != null
                                    ? 'New image picked'
                                    : 'Image option (saved)',
                                style: AdmText.body(),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _pickImage(i),
                              child: const Text('Change'),
                            ),
                          ],
                        ),
                      )
                    : AdmInput(
                        label: 'Option ${i + 1}',
                        controller: _options[i].text,
                        enabled: !fixed,
                        onChanged: (_) => _change(() {}),
                      ),
              ),
              if (!fixed && _options.length > 2)
                _remove(() => _change(() => _options.removeAt(i).dispose())),
            ],
          ),
        ),
      if (!fixed)
        Wrap(
          children: [
            _addRow('Add option', () => _change(() => _options.add(_Option()))),
            _addRow('Add image option', () => _pickImage(null)),
          ],
        ),
      Text(
        fixed
            ? 'Tick the right answer.'
            : multi
            ? 'Tick every correct option.'
            : 'Tick the one correct option.',
        style: AdmText.small(),
      ),
      if (_error('options') != null) _err(_error('options')!),
    ];
  }

  Future<void> _pickImage(int? at) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x == null || !mounted) return;
    _change(() {
      if (at == null) {
        _options.add(_Option(image: x.path));
      } else {
        _options[at].image = x.path;
        _options[at].existing = null;
      }
    });
  }

  List<Widget> _modelAnswer() => [
    _input(
      'model_answer',
      'Model answer (optional)',
      lines: 3,
      cap: TextCapitalization.sentences,
    ),
  ];

  List<Widget> _rubricRows() => [
    if (_rubrics.isNotEmpty) Text('Marking criteria', style: AdmText.label()),
    for (var i = 0; i < _rubrics.length; i++)
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: AdmInput(
              label: 'Criterion',
              controller: _rubrics[i].criteria,
              onChanged: (_) => _change(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AdmInput(
              label: 'Marks',
              controller: _rubrics[i].max,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _change(() {}),
            ),
          ),
          _remove(() => _change(() => _rubrics.removeAt(i).dispose())),
        ],
      ),
    _addRow(
      'Add marking criterion',
      () => _change(() => _rubrics.add(_Rubric())),
    ),
  ];

  List<Widget> _mediaRows() {
    final src = _v['media_source'] ?? 'url';
    return [
      _enum('media_source', 'Media from', 'Media from', const [
        {'key': 'url', 'label': 'A link (YouTube or direct)'},
        {'key': 'upload', 'label': 'A file from this phone'},
      ]),
      if (src == 'url')
        _input('media_url', 'Media link', keyboard: TextInputType.url)
      else ...[
        AdmRow(
          icon: Icons.attach_file_rounded,
          title: _mediaFile != null
              ? 'New file chosen'
              : (_mediaSaved ?? 'Choose a file'),
          subtitle:
              _error('media_file') ??
              (_mediaFile != null
                  ? 'Tap to choose another'
                  : (_mediaSaved != null
                        ? 'Kept unless you choose another'
                        : 'Up to 50 MB')),
          onTap: _pickMedia,
        ),
      ],
    ];
  }

  Future<void> _pickMedia() async {
    final p = await FilePicker.pickFiles();
    if (p.isEmpty || !mounted) return;
    final path = p.first.path;
    if (path == null) return;
    _change(() {
      _mediaFile = path;
      _errors.remove('media_file');
    });
  }

  // ---------- other languages ----------

  Future<void> _pickLanguage(_Translation t) async {
    final langs = asMapList(widget.options['languages']);
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: 'Language',
        search: true,
        load: (q) async => [
          for (var i = 0; i < langs.length; i++)
            if (q.isEmpty ||
                '${langs[i]['name']}'.toLowerCase().contains(q.toLowerCase()))
              Opt(i + 1, '${langs[i]['name']}'),
        ],
      ),
    );
    if (o == null || !mounted) return;
    _change(() {
      final l = langs[o.id - 1];
      t.code = '${l['code']}';
      t.name = '${l['name']}';
      _errors.remove('translations');
    });
  }

  // ---------- save ----------

  String? _check() {
    if (_type.isEmpty) {
      return 'Choose the question type.';
    }
    if (_c['statement']!.text.trim().isEmpty) {
      return 'Please enter the question.';
    }
    if (double.tryParse(_c['marks']!.text.trim()) == null) {
      return 'Please enter the marks.';
    }
    if (_school && (_sel['board'] == null || _sel['subject'] == null)) {
      return 'Choose the board and the subject.';
    }
    if (!_school && (_sel['university'] == null || _sel['major'] == null)) {
      return 'Choose the university and the major.';
    }
    if (_classify && _sel['difficulty_band'] == null) {
      return 'Choose the difficulty band, or switch classification off.';
    }
    switch (_mode) {
      case 'options':
        final filled = _options
            .where((o) => o.isImage || o.text.text.trim().isNotEmpty)
            .toList();
        if (filled.length < 2) {
          return 'Add at least 2 options.';
        }
        final right = filled.where((o) => o.correct).length;
        if (_type == 'msq' && right < 1) {
          return 'Tick at least one correct option.';
        }
        if (_type != 'msq' && right != 1) {
          return 'Tick exactly one correct option.';
        }
      case 'blanks':
        if (_blanks.every((b) => b.text.trim().isEmpty)) {
          return 'Add at least one blank answer.';
        }
      case 'match':
        final ok = _pairs
            .where(
              (p) =>
                  p.left.text.trim().isNotEmpty &&
                  p.right.text.trim().isNotEmpty,
            )
            .length;
        if (ok < 2) {
          return 'Add at least 2 complete pairs.';
        }
      case 'ordering':
        if (_order.where((i) => i.text.trim().isNotEmpty).length < 2) {
          return 'Add at least 2 steps.';
        }
      case 'numeric':
        if (double.tryParse(_c['numeric_answer']!.text.trim()) == null) {
          return 'Please enter the correct number.';
        }
      case 'media':
        if ((_v['media_source'] ?? 'url') == 'url' &&
            _c['media_url']!.text.trim().isEmpty) {
          return 'Please enter the media link.';
        }
        if ((_v['media_source'] ?? 'url') == 'upload' &&
            _mediaFile == null &&
            _mediaSaved == null) {
          return 'Please choose a media file.';
        }
    }
    return null;
  }

  ({Map<String, dynamic> fields, Map<String, String> files}) _body() {
    String t(String k) => _c[k]!.text.trim();
    final f = <String, dynamic>{};
    void put(String k, Object? v) {
      if (v != null && '$v'.isNotEmpty) f[k] = v;
    }

    final statement = t('statement');
    put(
      'statement',
      statement == plainFromHtml(_origStatement) && _origStatement.isNotEmpty
          ? _origStatement
          : htmlFromPlain(statement),
    );
    put('type', _type);
    put('code', t('code'));
    put('title', t('title'));
    put('audience', _v['audience']);
    put('academic_track', _track);
    for (final k in [
      'marks',
      'negative_marks',
      'passing_marks',
      'time_seconds',
      'suggested_time_seconds',
      'hint_text',
      'video_solution_url',
      'remarks',
      'learning_outcome',
      'curriculum_board_code',
      'curriculum_nep_outcome',
      'curriculum_competency',
      'curriculum_standard',
    ]) {
      put(k, t(k));
    }
    put('publish_status', _v['publish_status']);
    final ids = _school
        ? [
            'board',
            'grade',
            'subject',
            'chapter',
            'topic',
            'sub_topic',
            'medium',
          ]
        : ['university', 'degree_level', 'degree', 'major', 'semester'];
    for (final k in ids) {
      put('${k}_id', _sel[k]?.id);
    }
    f['use_question_classification'] = _classify ? '1' : '0';
    if (_classify) {
      put('bloom_level_id', _sel['bloom_level']?.id);
      put('difficulty_band_id', _sel['difficulty_band']?.id);
      put('difficulty_score', _v['difficulty_score']);
      put('cognitive_skill', _v['cognitive_skill']);
      final ex = t('explanation');
      put(
        'explanation',
        ex.isEmpty
            ? null
            : (ex == plainFromHtml(_origExplanation) &&
                      _origExplanation.isNotEmpty
                  ? _origExplanation
                  : htmlFromPlain(ex)),
      );
    }
    final files = <String, String>{};
    switch (_mode) {
      case 'options':
        final rows = <Map<String, dynamic>>[];
        for (final o in _options) {
          if (!o.isImage && o.text.text.trim().isEmpty) continue;
          final idx = rows.length;
          if (o.isImage) {
            rows.add({
              'option_text': o.text.text.trim(),
              'is_correct': o.correct,
              'content_type': 'image',
              'file_index': idx,
              if (o.image == null) 'existing_image': o.existing,
            });
            if (o.image != null) files['option_files[$idx]'] = o.image!;
          } else {
            rows.add({
              'option_text': o.text.text.trim(),
              'is_correct': o.correct,
              'content_type': 'text',
            });
          }
        }
        f['options'] = jsonEncode(rows);
      case 'blanks':
        f['blanks'] = jsonEncode([
          for (var i = 0; i < _blanks.length; i++)
            if (_blanks[i].text.trim().isNotEmpty)
              {'position': i + 1, 'correct_value': _blanks[i].text.trim()},
        ]);
      case 'match':
        f['match_pairs'] = jsonEncode([
          for (final p in _pairs)
            if (p.left.text.trim().isNotEmpty || p.right.text.trim().isNotEmpty)
              {
                'left_text': p.left.text.trim(),
                'right_text': p.right.text.trim(),
              },
        ]);
      case 'ordering':
        f['order_items'] = jsonEncode([
          for (final i in _order)
            if (i.text.trim().isNotEmpty) {'item_text': i.text.trim()},
        ]);
      case 'numeric':
        put('numeric_answer', t('numeric_answer'));
        put('numeric_tolerance', t('numeric_tolerance'));
      case 'text' || 'media':
        put('model_answer', t('model_answer'));
        f['rubrics'] = jsonEncode([
          for (final r in _rubrics)
            if (r.criteria.text.trim().isNotEmpty)
              {
                'criteria': r.criteria.text.trim(),
                'max_marks': double.tryParse(r.max.text.trim()) ?? 0,
              },
        ]);
        if (_mode == 'media') {
          put('media_source', _v['media_source'] ?? 'url');
          if ((_v['media_source'] ?? 'url') == 'url') {
            put('media_url', t('media_url'));
          } else if (_mediaFile != null) {
            files['media_file'] = _mediaFile!;
          }
        }
    }
    f['translations'] = jsonEncode([
      for (final tr in _tr)
        if (tr.code != null && tr.statement.text.trim().isNotEmpty)
          {
            'language': tr.code,
            'statement':
                tr.statement.text.trim() == plainFromHtml(tr.origStatement) &&
                    tr.origStatement.isNotEmpty
                ? tr.origStatement
                : htmlFromPlain(tr.statement.text.trim()),
            'explanation': tr.explanation.text.trim().isEmpty
                ? null
                : (tr.explanation.text.trim() ==
                              plainFromHtml(tr.origExplanation) &&
                          tr.origExplanation.isNotEmpty
                      ? tr.origExplanation
                      : htmlFromPlain(tr.explanation.text.trim())),
          },
    ]);
    return (fields: f, files: files);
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
    final b = _body();
    try {
      final message = await ref
          .read(questionBankRepoProvider)
          .save(widget.id, b.fields, b.files);
      if (!mounted) return;
      if (widget.id != null) ref.invalidate(questionDetailProvider(widget.id!));
      showToast(context, message);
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

  // ---------- the page ----------

  @override
  Widget build(BuildContext context) {
    final o = widget.options;
    List<Map<String, dynamic>> l(String k) => asMapList(o[k]);
    final board = _sel['board']?.id;
    final subject = _sel['subject']?.id;
    final chapter = _sel['chapter']?.id;
    final topic = _sel['topic']?.id;
    final uni = _sel['university']?.id;
    final level = _sel['degree_level']?.id;
    final degree = _sel['degree']?.id;
    final major = _sel['major']?.id;
    final maxTr = asInt(o['max_translations']) ?? 20;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: _edit ? 'Save changes' : 'Save question',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: _edit ? 'Edit question' : 'Add question',
              subtitle: _edit ? asStr(_q['code']) : null,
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
                    _section('Question', Icons.help_center_rounded, [
                      _enum(
                        'type',
                        'Question type',
                        'Question type',
                        l('types'),
                      ),
                      _input(
                        'statement',
                        'Question',
                        lines: 5,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'title',
                        'Short title (optional)',
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'code',
                        'Code (made for you if empty)',
                        cap: TextCapitalization.characters,
                      ),
                      _input(
                        'marks',
                        'Marks',
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      _input(
                        'negative_marks',
                        'Negative marks (optional)',
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      _input(
                        'passing_marks',
                        'Passing marks (optional)',
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                    ]),
                    if (_mode != 'none')
                      _section(
                        'Answer',
                        Icons.check_circle_outline_rounded,
                        _answer(),
                      ),
                    _section('Who it is for', Icons.school_rounded, [
                      _enum(
                        'academic_track',
                        'School or college',
                        'School or college',
                        l('tracks'),
                      ),
                      _enum('audience', 'Audience', 'Audience', l('audiences')),
                      if (_school) ...[
                        _master(
                          'board',
                          'Board',
                          'boards',
                          const {},
                          waiting: 'Select',
                        ),
                        _master('grade', 'Class', 'grades', {
                          'board_id': board,
                        }, ready: board != null),
                        _master('subject', 'Subject', 'subjects', {
                          'board_id': board,
                        }, ready: board != null),
                        _master('chapter', 'Chapter', 'chapters', {
                          'subject_id': subject,
                        }, ready: subject != null),
                        _master(
                          'topic',
                          'Topic',
                          'topics',
                          {'chapter_id': chapter},
                          ready: chapter != null,
                          console: true,
                        ),
                        _master(
                          'sub_topic',
                          'Sub-topic',
                          'sub_topics',
                          {'topic_id': topic},
                          ready: topic != null,
                          console: true,
                        ),
                        _master('medium', 'Medium', 'mediums', {
                          'board_id': board,
                        }, ready: board != null),
                      ] else ...[
                        _master(
                          'university',
                          'University',
                          'universities',
                          const {},
                          waiting: 'Select',
                        ),
                        _master(
                          'degree_level',
                          'Degree level',
                          'degree-levels',
                          {'university_id': uni},
                          ready: uni != null,
                        ),
                        _master('degree', 'Degree', 'degrees', {
                          'university_id': uni,
                          'degree_level_id': level,
                        }, ready: uni != null),
                        _master('major', 'Major', 'majors', {
                          'university_id': uni,
                          'degree_id': degree,
                        }, ready: uni != null),
                        _master('semester', 'Semester', 'semesters', {
                          'major_id': major,
                        }, ready: major != null),
                      ],
                    ]),
                    _section('Classification', Icons.insights_rounded, [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Classify this question',
                          style: AdmText.body(),
                        ),
                        subtitle: Text(
                          'Difficulty, bloom level, skill and explanation.',
                          style: AdmText.small(),
                        ),
                        value: _classify,
                        onChanged: (v) => _change(() => _classify = v),
                      ),
                      if (_classify) ...[
                        _master(
                          'difficulty_band',
                          'Difficulty band',
                          'difficulty_bands',
                          const {},
                          console: true,
                          waiting: 'Select',
                        ),
                        _enum(
                          'difficulty_score',
                          'Difficulty score (1-5)',
                          'Difficulty score',
                          l('difficulty_scores'),
                          clear: true,
                        ),
                        _master(
                          'bloom_level',
                          'Bloom level',
                          'bloom_levels',
                          const {},
                          console: true,
                          waiting: 'Select',
                        ),
                        _enum(
                          'cognitive_skill',
                          'Skill',
                          'Skill',
                          l('cognitive_skills'),
                          clear: true,
                        ),
                        _input(
                          'explanation',
                          'Explanation (optional)',
                          lines: 3,
                          cap: TextCapitalization.sentences,
                        ),
                      ],
                    ]),
                    _section(
                      'Help and timing',
                      Icons.lightbulb_outline_rounded,
                      [
                        _input(
                          'hint_text',
                          'Hint (optional)',
                          lines: 2,
                          cap: TextCapitalization.sentences,
                        ),
                        _input(
                          'video_solution_url',
                          'Video solution link (optional)',
                          keyboard: TextInputType.url,
                        ),
                        _input(
                          'time_seconds',
                          'Time to answer, seconds (optional)',
                          keyboard: TextInputType.number,
                        ),
                        _input(
                          'suggested_time_seconds',
                          'Suggested time, seconds (optional)',
                          keyboard: TextInputType.number,
                        ),
                      ],
                    ),
                    _section('Other languages', Icons.translate_rounded, [
                      for (var i = 0; i < _tr.length; i++)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AdmSelect(
                              label: 'Language',
                              value: _tr[i].name,
                              errorText: _error('translations'),
                              onTap: () => _pickLanguage(_tr[i]),
                            ),
                            AdmInput(
                              label: 'Question in this language',
                              controller: _tr[i].statement,
                              lines: 3,
                              onChanged: (_) => _change(() {}),
                            ),
                            AdmInput(
                              label: 'Explanation (optional)',
                              controller: _tr[i].explanation,
                              lines: 2,
                              onChanged: (_) => _change(() {}),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _change(() => _tr.removeAt(i).dispose()),
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Remove language'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Adm.bad,
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (_tr.length < maxTr)
                        _addRow(
                          'Add a language',
                          () => _change(() => _tr.add(_Translation())),
                        ),
                    ]),
                    _section('Curriculum', Icons.menu_book_rounded, [
                      _input(
                        'learning_outcome',
                        'Learning outcome (optional)',
                        lines: 2,
                      ),
                      _input('curriculum_board_code', 'Board code (optional)'),
                      _input(
                        'curriculum_nep_outcome',
                        'NEP outcome (optional)',
                        lines: 2,
                      ),
                      _input(
                        'curriculum_competency',
                        'Competency (optional)',
                        lines: 2,
                      ),
                      _input('curriculum_standard', 'Standard (optional)'),
                    ]),
                    _section('Status', Icons.flag_rounded, [
                      _enum(
                        'publish_status',
                        'Status',
                        'Status',
                        l('statuses'),
                      ),
                      _input(
                        'remarks',
                        'Remarks (optional)',
                        lines: 2,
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
}
