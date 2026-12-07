import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contests_data.dart';

/// The website keeps these as formatted text; the phone edits plain text.
String plainFromHtml(String? html) => (html ?? '')
    .replaceAll(
      RegExp(r'</p>|<br\s*/?>|</li>|</h[1-6]>', caseSensitive: false),
      '\n',
    )
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

String htmlFromPlain(String text) => text
    .split(RegExp(r'\n\s*\n'))
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .map(
      (p) =>
          '<p>${p.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('\n', '<br>')}</p>',
    )
    .join();

String _two(int n) => n.toString().padLeft(2, '0');

String showDateTime(String? v) {
  final d = DateTime.tryParse(v ?? '');
  if (d == null) return '';
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${m[d.month - 1]} ${d.year}, ${_two(d.hour)}:${_two(d.minute)}';
}

Future<String?> pickDateTime(BuildContext context, String? current) async {
  final now = DateTime.now();
  final cur = DateTime.tryParse(current ?? '') ?? now;
  final d = await showDatePicker(
    context: context,
    initialDate: cur,
    firstDate: DateTime(now.year - 3),
    lastDate: DateTime(now.year + 6),
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute),
  );
  if (t == null) return null;
  return '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(t.hour)}:${_two(t.minute)}';
}

Future<Opt?> _pickLocal(
  BuildContext context,
  String title,
  List<Opt> items, {
  int? selected,
}) => showModalBottomSheet<Opt>(
  context: context,
  isScrollControlled: true,
  builder: (_) => PickerSheet(
    title: title,
    search: items.length > 8,
    selectedId: selected,
    load: (q) async => [
      for (final o in items)
        if (o.text.toLowerCase().contains(q.toLowerCase())) o,
    ],
  ),
);

Future<Opt?> _pickSearch(
  BuildContext context,
  String title,
  Future<List<Opt>> Function(String q) load,
) => showModalBottomSheet<Opt>(
  context: context,
  isScrollControlled: true,
  builder: (_) => PickerSheet(
    title: title,
    search: true,
    load: (q) async => q.trim().length < 2 ? <Opt>[] : load(q.trim()),
  ),
);

List<Opt> _opts(List<Map<String, dynamic>> l) => [
  for (final o in l)
    if (asInt(o['id']) != null) Opt(asInt(o['id'])!, asStr(o['name']) ?? ''),
];

Widget _card(String title, VoidCallback onRemove, List<Widget> children) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AdmPanel(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: AdmText.title())),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline_rounded, color: Adm.bad),
                onPressed: onRemove,
              ),
            ],
          ),
          ...children,
        ],
      ),
    );

class _EditorShell extends StatelessWidget {
  const _EditorShell({
    required this.title,
    required this.note,
    required this.onDone,
    required this.onAdd,
    required this.addLabel,
    required this.children,
    this.error,
  });
  final String title;
  final String note;
  final String addLabel;
  final String? error;
  final VoidCallback onDone;
  final VoidCallback onAdd;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: AdmBottomBar(
      note: error,
      child: AdmButton(label: 'Done', onPressed: onDone),
    ),
    body: Column(
      children: [
        AdmHero(title: title, bottom: 14),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(note, style: AdmText.small()),
              ),
              ...children,
              AdmButton(label: addLabel, onPressed: onAdd),
            ],
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- schedule

/// Different start / end times for a level, country, state, board, university,
/// school or college. Returns the rows (or null if closed with Back).
class ScheduleEditor extends ConsumerStatefulWidget {
  const ScheduleEditor({
    super.key,
    required this.rows,
    required this.options,
    required this.levels,
  });
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic> options;
  final Map<int, String> levels;

  @override
  ConsumerState<ScheduleEditor> createState() => _ScheduleState();
}

class _ScheduleState extends ConsumerState<ScheduleEditor> {
  late final List<Map<String, dynamic>> _rows = [
    for (final r in widget.rows) {...r},
  ];
  String? _error;

  List<Map<String, dynamic>> _list(String k) => asMapList(widget.options[k]);

  void _set(Map<String, dynamic> r, Map<String, Object?> v) =>
      setState(() => r.addAll(v));

  Widget _pick(
    String label,
    String? value,
    VoidCallback? onTap, {
    String? waiting,
  }) => AdmSelect(
    label: label,
    value: value,
    onTap: onTap,
    waiting: waiting ?? 'Select the field above first',
  );

  Widget _row(int i) {
    final r = _rows[i];
    final country = asInt(r['country_id']);
    return _card('Window ${i + 1}', () => setState(() => _rows.removeAt(i)), [
      _pick(
        'Quiz level',
        asStr(r['quiz_level_name']) ?? 'All levels',
        widget.levels.isEmpty
            ? null
            : () async {
                final o = await _pickLocal(context, 'Quiz level', [
                  const Opt(0, 'All levels'),
                  for (final e in widget.levels.entries) Opt(e.key, e.value),
                ], selected: asInt(r['quiz_level_id']) ?? 0);
                if (o != null) {
                  _set(r, {
                    'quiz_level_id': o.id == 0 ? null : o.id,
                    'quiz_level_name': o.id == 0 ? null : o.text,
                  });
                }
              },
      ),
      _pick('Country', asStr(r['country_name']), () async {
        final o = await _pickLocal(
          context,
          'Country',
          _opts(_list('countries')),
          selected: country,
        );
        if (o != null && o.id != country) {
          _set(r, {
            'country_id': o.id,
            'country_name': o.text,
            'state_id': null,
            'state_name': null,
            'board_id': null,
            'board_name': null,
            'university_id': null,
            'university_name': null,
          });
        }
      }),
      _pick(
        'State (optional)',
        asStr(r['state_name']),
        country == null
            ? null
            : () async {
                final o = await _pickLocal(context, 'State', [
                  const Opt(0, 'Any state'),
                  ..._opts([
                    for (final s in _list('states'))
                      if (asInt(s['country_id']) == country) s,
                  ]),
                ], selected: asInt(r['state_id']) ?? 0);
                if (o != null) {
                  _set(r, {
                    'state_id': o.id == 0 ? null : o.id,
                    'state_name': o.id == 0 ? null : o.text,
                  });
                }
              },
      ),
      _pick(
        'Board (schools)',
        asStr(r['board_name']),
        country == null
            ? null
            : () async {
                final o = await _pickLocal(context, 'Board', [
                  const Opt(0, 'No board'),
                  ..._opts([
                    for (final b in _list('boards'))
                      if (asInt(b['country_id']) == country) b,
                  ]),
                ], selected: asInt(r['board_id']) ?? 0);
                if (o != null) {
                  _set(r, {
                    'board_id': o.id == 0 ? null : o.id,
                    'board_name': o.id == 0 ? null : o.text,
                    if (o.id != 0) ...{
                      'university_id': null,
                      'university_name': null,
                      'college_id': null,
                      'college_name': null,
                    },
                  });
                }
              },
      ),
      _pick(
        'University (colleges)',
        asStr(r['university_name']),
        country == null
            ? null
            : () async {
                final o = await _pickLocal(context, 'University', [
                  const Opt(0, 'No university'),
                  ..._opts([
                    for (final u in _list('universities'))
                      if (asInt(u['country_id']) == country) u,
                  ]),
                ], selected: asInt(r['university_id']) ?? 0);
                if (o != null) {
                  _set(r, {
                    'university_id': o.id == 0 ? null : o.id,
                    'university_name': o.id == 0 ? null : o.text,
                    if (o.id != 0) ...{
                      'board_id': null,
                      'board_name': null,
                      'school_id': null,
                      'school_name': null,
                    },
                  });
                }
              },
      ),
      _pick('School (optional)', asStr(r['school_name']), () async {
        final o = await _pickSearch(
          context,
          'Search school',
          (q) async => [
            for (final c
                in await ref
                    .read(contestsRepoProvider)
                    .searchCampuses('school', q))
              Opt(asInt(c['id'])!, asStr(c['name']) ?? ''),
          ],
        );
        if (o != null) {
          _set(r, {
            'school_id': o.id,
            'school_name': o.text,
            'college_id': null,
            'college_name': null,
          });
        }
      }),
      _pick('College (optional)', asStr(r['college_name']), () async {
        final o = await _pickSearch(
          context,
          'Search college',
          (q) async => [
            for (final c
                in await ref
                    .read(contestsRepoProvider)
                    .searchCampuses('college', q))
              Opt(asInt(c['id'])!, asStr(c['name']) ?? ''),
          ],
        );
        if (o != null) {
          _set(r, {
            'college_id': o.id,
            'college_name': o.text,
            'school_id': null,
            'school_name': null,
          });
        }
      }),
      for (final k in const [('starts_at', 'Starts'), ('ends_at', 'Ends')])
        _pick(
          k.$2,
          (asStr(r[k.$1]) ?? '').isEmpty ? null : showDateTime(asStr(r[k.$1])),
          () async {
            final v = await pickDateTime(context, asStr(r[k.$1]));
            if (v != null) _set(r, {k.$1: v});
          },
        ),
    ]);
  }

  void _done() {
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      final n = 'Window ${i + 1}';
      if (asInt(r['country_id']) == null) {
        return setState(() => _error = '$n needs a country.');
      }
      final s = DateTime.tryParse(asStr(r['starts_at']) ?? '');
      final e = DateTime.tryParse(asStr(r['ends_at']) ?? '');
      if (s == null || e == null) {
        return setState(() => _error = '$n needs a start and an end time.');
      }
      if (e.isBefore(s)) {
        return setState(() => _error = '$n ends before it starts.');
      }
    }
    Navigator.pop(context, _rows);
  }

  @override
  Widget build(BuildContext context) => _EditorShell(
    title: 'Schedule windows',
    note:
        'Give some students a different start and end time than the contest dates. Pick who it is for.',
    addLabel: 'Add window',
    error: _error,
    onAdd: () => setState(() {
      _error = null;
      _rows.add({});
    }),
    onDone: _done,
    children: [for (var i = 0; i < _rows.length; i++) _row(i)],
  );
}

// --------------------------------------------------------------- materials

/// Reading material: a title with a link or a file, for a quiz level.
class MaterialsEditor extends StatefulWidget {
  const MaterialsEditor({
    super.key,
    required this.rows,
    required this.levels,
    required this.quiz,
  });

  /// Keys: existing_id, title, quiz_level_id, quiz_level_name, external_url,
  /// file_name (saved), file (picked path).
  final List<Map<String, dynamic>> rows;
  final Map<int, String> levels;
  final bool quiz;

  @override
  State<MaterialsEditor> createState() => _MaterialsState();
}

class _MaterialsState extends State<MaterialsEditor> {
  late final List<Map<String, dynamic>> _rows = [
    for (final r in widget.rows) {...r},
  ];
  final _title = <TextEditingController>[];
  final _link = <TextEditingController>[];
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final r in _rows) {
      _title.add(TextEditingController(text: asStr(r['title']) ?? ''));
      _link.add(TextEditingController(text: asStr(r['external_url']) ?? ''));
    }
  }

  @override
  void dispose() {
    for (final c in [..._title, ..._link]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _file(int i) async {
    final p = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'ppt',
        'pptx',
        'mp3',
        'mp4',
      ],
    );
    final path = p.isEmpty ? null : p.first.path;
    if (path != null && mounted) setState(() => _rows[i]['file'] = path);
  }

  Widget _row(int i) {
    final r = _rows[i];
    final file = asStr(r['file']);
    return _card(
      'Material ${i + 1}',
      () => setState(() {
        _rows.removeAt(i);
        _title.removeAt(i).dispose();
        _link.removeAt(i).dispose();
      }),
      [
        AdmInput(
          label: 'Title',
          controller: _title[i],
          capitalization: TextCapitalization.sentences,
        ),
        if (widget.quiz)
          AdmSelect(
            label: 'Quiz level',
            value: asStr(r['quiz_level_name']),
            onTap: () async {
              final o = await _pickLocal(context, 'Quiz level', [
                for (final e in widget.levels.entries) Opt(e.key, e.value),
              ], selected: asInt(r['quiz_level_id']));
              if (o != null) {
                setState(() {
                  r['quiz_level_id'] = o.id;
                  r['quiz_level_name'] = o.text;
                });
              }
            },
          ),
        AdmInput(
          label: 'Link (optional)',
          controller: _link[i],
          keyboard: TextInputType.url,
        ),
        AdmSelect(
          label: 'File (optional)',
          value: file != null
              ? file.split(RegExp(r'[\\/]')).last
              : (asStr(r['file_name']) != null
                    ? 'Saved: ${asStr(r['file_name'])}'
                    : null),
          icon: Icons.attach_file_rounded,
          onTap: () => _file(i),
        ),
      ],
    );
  }

  void _done() {
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      final n = 'Material ${i + 1}';
      if (_title[i].text.trim().isEmpty) {
        return setState(() => _error = '$n needs a title.');
      }
      if (widget.quiz && asInt(r['quiz_level_id']) == null) {
        return setState(() => _error = '$n needs a quiz level.');
      }
      final hasFile = asStr(r['file']) != null || asStr(r['file_name']) != null;
      if (_link[i].text.trim().isEmpty && !hasFile) {
        return setState(() => _error = '$n needs a link or a file.');
      }
      r['title'] = _title[i].text.trim();
      r['external_url'] = _link[i].text.trim();
    }
    Navigator.pop(context, _rows);
  }

  @override
  Widget build(BuildContext context) => _EditorShell(
    title: 'Reading materials',
    note: 'Study material students can open: a link or a file.',
    addLabel: 'Add material',
    error: _error,
    onAdd: () => setState(() {
      _error = null;
      _rows.add({});
      _title.add(TextEditingController());
      _link.add(TextEditingController());
    }),
    onDone: _done,
    children: [for (var i = 0; i < _rows.length; i++) _row(i)],
  );
}

// ---------------------------------------------------------------- sections

/// Page sections of the public contest page: text or a table.
class SectionsEditor extends StatefulWidget {
  const SectionsEditor({
    super.key,
    required this.rows,
    required this.kinds,
    required this.placements,
  });

  /// Keys: heading, kind, placement, body (html), columns, rows, icon (saved
  /// path), icon_file (picked path).
  final List<Map<String, dynamic>> rows;
  final List<Map<String, dynamic>> kinds;
  final List<Map<String, dynamic>> placements;

  @override
  State<SectionsEditor> createState() => _SectionsState();
}

class _Sec {
  _Sec(Map<String, dynamic> r)
    : data = {
        ...r,
        // An older type (e.g. "prose") is a text section.
        'kind': asStr(r['kind']) == 'table' ? 'table' : 'text',
      },
      heading = TextEditingController(text: asStr(r['heading']) ?? ''),
      body = TextEditingController(text: plainFromHtml(asStr(r['body']))),
      firstBody = plainFromHtml(asStr(r['body'])),
      columns = [
        for (final c in asListOf(r['columns']))
          TextEditingController(text: '$c'),
      ],
      cells = [
        for (final row in asListOf(r['rows']))
          [for (final c in asListOf(row)) TextEditingController(text: '$c')],
      ];
  final Map<String, dynamic> data;
  final TextEditingController heading;
  final TextEditingController body;
  final String firstBody;
  final List<TextEditingController> columns;
  final List<List<TextEditingController>> cells;
  void dispose() {
    heading.dispose();
    body.dispose();
    for (final c in columns) {
      c.dispose();
    }
    for (final r in cells) {
      for (final c in r) {
        c.dispose();
      }
    }
  }
}

List<Object?> asListOf(Object? v) => v is List ? v : const [];

class _SectionsState extends State<SectionsEditor> {
  late final List<_Sec> _s = [for (final r in widget.rows) _Sec(r)];
  String? _error;

  @override
  void dispose() {
    for (final s in _s) {
      s.dispose();
    }
    super.dispose();
  }

  String _label(List<Map<String, dynamic>> l, String? key) {
    for (final o in l) {
      if (asStr(o['key']) == key) return asStr(o['label']) ?? '$key';
    }
    return '$key';
  }

  Future<void> _choose(
    String title,
    List<Map<String, dynamic>> items,
    String field,
    _Sec s,
  ) async {
    final o = await _pickLocal(context, title, [
      for (var i = 0; i < items.length; i++)
        Opt(i + 1, asStr(items[i]['label']) ?? ''),
    ]);
    if (o != null) {
      setState(() => s.data[field] = asStr(items[o.id - 1]['key']));
    }
  }

  Future<void> _icon(_Sec s) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (x != null && mounted) setState(() => s.data['icon_file'] = x.path);
  }

  void _addColumn(_Sec s) => setState(() {
    s.columns.add(TextEditingController());
    for (final r in s.cells) {
      r.add(TextEditingController());
    }
  });

  void _removeColumn(_Sec s, int c) => setState(() {
    s.columns.removeAt(c).dispose();
    for (final r in s.cells) {
      r.removeAt(c).dispose();
    }
  });

  Widget _table(_Sec s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Columns', style: AdmText.label(Adm.ink)),
      const SizedBox(height: 6),
      for (var c = 0; c < s.columns.length; c++)
        Row(
          children: [
            Expanded(
              child: AdmInput(
                label: 'Column ${c + 1}',
                controller: s.columns[c],
              ),
            ),
            IconButton(
              tooltip: 'Remove column',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => _removeColumn(s, c),
            ),
          ],
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: s.columns.length >= 8 ? null : () => _addColumn(s),
          child: const Text('Add column'),
        ),
      ),
      for (var r = 0; r < s.cells.length; r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: Adm.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Row ${r + 1}',
                          style: AdmText.label(Adm.ink),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove row',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          for (final c in s.cells.removeAt(r)) {
                            c.dispose();
                          }
                        }),
                      ),
                    ],
                  ),
                  for (var c = 0; c < s.columns.length; c++)
                    AdmInput(
                      label: s.columns[c].text.trim().isEmpty
                          ? 'Column ${c + 1}'
                          : s.columns[c].text.trim(),
                      controller: s.cells[r][c],
                    ),
                ],
              ),
            ),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: s.columns.isEmpty || s.cells.length >= 40
              ? null
              : () => setState(
                  () => s.cells.add([
                    for (final _ in s.columns) TextEditingController(),
                  ]),
                ),
          child: const Text('Add row'),
        ),
      ),
    ],
  );

  Widget _section(int i) {
    final s = _s[i];
    final table = s.data['kind'] == 'table';
    return _card(
      'Section ${i + 1}',
      () => setState(() => _s.removeAt(i).dispose()),
      [
        AdmInput(
          label: 'Heading',
          controller: s.heading,
          capitalization: TextCapitalization.words,
        ),
        AdmSelect(
          label: 'Type',
          value: _label(widget.kinds, asStr(s.data['kind']) ?? 'text'),
          onTap: () => _choose('Type', widget.kinds, 'kind', s),
        ),
        AdmSelect(
          label: 'Shown on',
          value: _label(
            widget.placements,
            asStr(s.data['placement']) ?? 'info',
          ),
          onTap: () => _choose('Shown on', widget.placements, 'placement', s),
        ),
        if (table)
          _table(s)
        else
          AdmInput(
            label: 'Text',
            controller: s.body,
            lines: 5,
            capitalization: TextCapitalization.sentences,
          ),
        AdmSelect(
          label: 'Icon (optional)',
          value: asStr(s.data['icon_file']) != null
              ? asStr(s.data['icon_file'])!.split(RegExp(r'[\\/]')).last
              : ((asStr(s.data['icon']) ?? '').isNotEmpty
                    ? 'Saved icon'
                    : null),
          icon: Icons.image_rounded,
          onTap: () => _icon(s),
        ),
      ],
    );
  }

  void _done() {
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < _s.length; i++) {
      final s = _s[i];
      final n = 'Section ${i + 1}';
      if (s.heading.text.trim().isEmpty) {
        return setState(() => _error = '$n needs a heading.');
      }
      final table = s.data['kind'] == 'table';
      if (table && s.columns.every((c) => c.text.trim().isEmpty)) {
        return setState(() => _error = '$n needs at least one column.');
      }
      if (!table && s.body.text.trim().isEmpty) {
        return setState(() => _error = '$n needs some text.');
      }
      out.add({
        ...s.data,
        'heading': s.heading.text.trim(),
        'kind': table ? 'table' : 'text',
        'placement': asStr(s.data['placement']) ?? 'info',
        // Formatted text is only replaced when it was really edited.
        'body': s.body.text.trim() == s.firstBody
            ? (asStr(s.data['body']) ?? '')
            : htmlFromPlain(s.body.text),
        'columns': [for (final c in s.columns) c.text.trim()],
        'rows': [
          for (final r in s.cells) [for (final c in r) c.text.trim()],
        ],
      });
    }
    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) => _EditorShell(
    title: 'Page sections',
    note:
        'Extra blocks on the contest page: text or a table, on the Info or Award tab.',
    addLabel: 'Add section',
    error: _error,
    onAdd: () => setState(() {
      _error = null;
      _s.add(_Sec({'kind': 'text', 'placement': 'info'}));
    }),
    onDone: _done,
    children: [for (var i = 0; i < _s.length; i++) _section(i)],
  );
}
