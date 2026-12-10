import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/util/json.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'contest_form_extras.dart';
import 'contests_data.dart';

/// The website's Add / Edit contest page. Parts the app does not edit yet
/// (schedule windows, reading materials, page sections, class ranges) are kept
/// as they are by the server when a contest is saved.
class ContestFormScreen extends ConsumerWidget {
  const ContestFormScreen({super.key, this.id});

  /// Null = a new contest.
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opts = ref.watch(contestFormOptionsProvider);
    final saved = id == null ? null : ref.watch(contestFormProvider(id!));
    final err = opts.hasError || (saved?.hasError ?? false);
    final ready = opts.hasValue && (saved == null || saved.hasValue);
    return Scaffold(
      appBar: ready
          ? null
          : AppBar(title: Text(id == null ? 'Add contest' : 'Edit contest')),
      body: ready
          ? _Form(id: id, options: opts.value!, saved: saved?.value)
          : err
          ? Center(
              child: TextButton(
                onPressed: () {
                  ref.invalidate(contestFormOptionsProvider);
                  if (id != null) ref.invalidate(contestFormProvider(id!));
                },
                child: const Text('Could not load. Tap to retry.'),
              ),
            )
          : const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
    );
  }
}

class _Fee {
  _Fee({
    this.country,
    this.board,
    String base = '',
    String rate = '1',
    String gst = '',
  }) : base = TextEditingController(text: base),
       rate = TextEditingController(text: rate),
       gst = TextEditingController(text: gst);
  Opt? country;
  Opt? board;
  final TextEditingController base;
  final TextEditingController rate;
  final TextEditingController gst;
  void dispose() {
    base.dispose();
    rate.dispose();
    gst.dispose();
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
  bool get _edit => widget.id != null;
  Map<String, dynamic> get _s => widget.saved ?? const {};

  static const _textKeys = [
    'name',
    'code',
    'short_description',
    'description',
    'student_instructions',
    'promo_video_url',
    'organised_by',
    'supported_by',
    'collaboration_with',
    'remarks',
    'award_date',
    'featured_sort_order',
  ];
  static const _rich = ['description', 'student_instructions'];
  static const _dateKeys = [
    'registration_start_at',
    'registration_end_at',
    'contest_start_at',
    'contest_end_at',
  ];

  late final Map<String, TextEditingController> _c = {
    for (final k in _textKeys)
      k: TextEditingController(
        text: _rich.contains(k)
            ? _plain(asStr(_s[k]))
            : (asStr(_s[k]) ?? (k == 'featured_sort_order' ? '0' : '')),
      ),
  };
  late final Map<String, String> _first = {
    for (final k in _rich) k: _plain(asStr(_s[k])),
  };
  late final Map<String, String?> _dates = {
    for (final k in [..._dateKeys, 'result_date']) k: asStr(_s[k]),
  };
  late String _type = asStr(_s['type']) ?? 'quiz';
  late String _audience = asStr(_s['audience']) ?? '';
  late String _feeType = asStr(_s['fee_type']) ?? 'free';
  late String _status = asStr(_s['lifecycle_status']) ?? 'draft';
  late String _jury = asStr(_s['jury_mode']) ?? 'online';
  late int? _year = asInt(_s['academic_year_id']);
  late bool _featured = asBool(_s['is_featured']);
  late bool _onCountry = _edit ? asBool(_s['show_on_country_profile']) : true;
  late bool _classification = _edit
      ? asBool(_s['show_question_classification'])
      : true;

  late final Map<String, Map<int, String>> _multi = {
    'categories': _named('contest_category_ids', 'categories'),
    'levels': _named('quiz_level_ids', 'quiz_levels'),
    'countries': _named('visibility_country_ids', 'countries'),
    'states': _named('visibility_state_ids', 'states'),
    'mediums': _named('visibility_medium_ids', 'mediums'),
    'semesters': {
      for (final o in asMapList(_s['visibility_semesters']))
        if (asInt(o['id']) != null) asInt(o['id'])!: asStr(o['name']) ?? '',
    },
    'cities': {},
  };
  late final List<_Fee> _fees = [
    for (final f in asMapList(_s['contest_fees']))
      _Fee(
        country: _opt('countries', asInt(f['country_id'])),
        board: _opt('boards', asInt(f['board_id'])),
        base: _num(f['base_amount_inr']),
        rate: _num(f['exchange_rate']),
        gst: _num(f['gst_rate']),
      ),
  ];
  final _files = <String, String>{};

  // Parts with their own editor. Sent only when opened and changed, so a
  // save never touches what was not edited.
  late List<Map<String, dynamic>> _schedule = [
    for (final r in asMapList(_s['schedule_windows'])) {...r},
  ];
  late List<Map<String, dynamic>> _materials = [
    for (final r in asMapList(_s['reading_materials']))
      {
        'existing_id': asInt(r['id']),
        'title': asStr(r['title']) ?? '',
        'quiz_level_id': asInt(r['quiz_level_id']),
        'quiz_level_name': asStr(r['quiz_level_name']),
        'external_url': asStr(r['external_url']) ?? '',
        'file_name': asStr(r['file_name']),
      },
  ];
  late List<Map<String, dynamic>> _sections = [
    for (final r in asMapList(_s['page_sections'])) {...r},
  ];
  bool _scheduleTouched = false;
  bool _materialsTouched = false;
  bool _sectionsTouched = false;

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;
  bool _semDirty = false;

  @override
  void initState() {
    super.initState();
    final ids = _ids(_s['visibility_city_ids']);
    if (ids.isNotEmpty) {
      unawaited(
        ref.read(contestsRepoProvider).searchCities('', ids: ids).then((rows) {
          if (!mounted) return;
          setState(() {
            _multi['cities'] = {
              for (final r in rows) asInt(r['id'])!: asStr(r['name']) ?? '',
            };
          });
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final f in _fees) {
      f.dispose();
    }
    super.dispose();
  }

  static List<int> _ids(Object? v) =>
      v is List ? [for (final x in v) ?asInt(x)] : const [];

  List<Map<String, dynamic>> _list(String key) =>
      asMapList(widget.options[key]);

  Map<int, String> _named(String savedKey, String optionsKey) {
    final names = {
      for (final o in _list(optionsKey))
        if (asInt(o['id']) != null) asInt(o['id'])!: asStr(o['name']) ?? '',
    };
    return {for (final v in _ids(_s[savedKey])) v: names[v] ?? '#$v'};
  }

  Opt? _opt(String key, int? id) {
    if (id == null) return null;
    for (final o in _list(key)) {
      if (asInt(o['id']) == id) return Opt(id, asStr(o['name']) ?? '');
    }
    return null;
  }

  static String _num(Object? v) {
    final d = double.tryParse('${v ?? ''}');
    if (d == null) return '';
    return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
  }

  /// The website keeps these as formatted text; the phone edits plain text.
  static String _plain(String? html) => (html ?? '')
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

  static String _html(String text) => text
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .map(
        (p) =>
            '<p>${p.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('\n', '<br>')}</p>',
      )
      .join();

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  String? _err(String key) => _errors[key]?.first;

  String _label(String optionsKey, String key) {
    for (final o in _list(optionsKey)) {
      if (asStr(o['key']) == key) return asStr(o['label']) ?? key;
    }
    return key;
  }

  Future<void> _pickKey(
    String title,
    String optionsKey,
    String current,
    void Function(String) set,
  ) async {
    FocusScope.of(context).unfocus();
    final items = _list(optionsKey);
    final idx = {
      for (var i = 0; i < items.length; i++)
        i + 1: asStr(items[i]['key']) ?? '',
    };
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: false,
        selectedId: idx.entries
            .where((e) => e.value == current)
            .map((e) => e.key)
            .firstOrNull,
        load: (_) async => [
          for (var i = 0; i < items.length; i++)
            Opt(i + 1, asStr(items[i]['label']) ?? ''),
        ],
      ),
    );
    if (o != null && mounted) _change(() => set(idx[o.id] ?? current));
  }

  Future<Opt?> _pickOne(
    String title,
    String optionsKey, {
    int? selected,
    bool Function(Map<String, dynamic>)? where,
  }) => showModalBottomSheet<Opt>(
    context: context,
    isScrollControlled: true,
    builder: (_) => PickerSheet(
      title: title,
      search: true,
      selectedId: selected,
      load: (q) async => [
        for (final o in _list(optionsKey))
          if ((where?.call(o) ?? true) &&
              (asStr(o['name']) ?? '').toLowerCase().contains(q.toLowerCase()))
            Opt(asInt(o['id'])!, asStr(o['name']) ?? ''),
      ],
    ),
  );

  Future<void> _pickMany(String title, String key, String optionsKey) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final r = await showModalBottomSheet<Map<int, String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MultiSheet(
        title: title,
        selected: _multi[key]!,
        load: key == 'cities' || key == 'semesters'
            ? (q) async => [
                for (final r
                    in key == 'cities'
                        ? await ref.read(contestsRepoProvider).searchCities(q)
                        : await ref
                              .read(contestsRepoProvider)
                              .searchSemesters(q))
                  Opt(asInt(r['id'])!, asStr(r['name']) ?? ''),
              ]
            : (q) async => [
                for (final o in _list(optionsKey))
                  if ((asStr(o['name']) ?? '').toLowerCase().contains(
                    q.toLowerCase(),
                  ))
                    Opt(asInt(o['id'])!, asStr(o['name']) ?? ''),
              ],
        needsSearch: key == 'cities' || key == 'semesters',
      ),
    );
    if (r != null && mounted) {
      _change(() {
        _multi[key] = r;
        if (key == 'semesters') _semDirty = true;
      });
    }
  }

  String _summary(String key) {
    final m = _multi[key]!;
    if (m.isEmpty) return '';
    final names = m.values.toList();
    return names.length <= 2
        ? names.join(', ')
        : '${names.take(2).join(', ')} +${names.length - 2}';
  }

  static String _show(String? v) {
    if (v == null || v.isEmpty) return '';
    final d = DateTime.tryParse(v);
    if (d == null) return v;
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
    final t = v.contains('T') || v.contains(' ')
        ? ', ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'
        : '';
    return '${d.day} ${m[d.month - 1]} ${d.year}$t';
  }

  Future<void> _pickDate(String key, {bool time = true}) async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final cur = DateTime.tryParse(_dates[key] ?? '') ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: cur,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 6),
    );
    if (d == null || !mounted) return;
    var hh = 0, mm = 0;
    if (time) {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute),
      );
      if (t == null || !mounted) return;
      hh = t.hour;
      mm = t.minute;
    }
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${d.year}-${two(d.month)}-${two(d.day)}';
    _change(() {
      _dates[key] = time ? '${day}T${two(hh)}:${two(mm)}' : day;
      _errors.remove(key);
    });
  }

  Widget _dateField(String key, String label, {bool time = true}) {
    final set = (_dates[key] ?? '').isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdmSelect(
          label: label,
          value: set ? _show(_dates[key]) : null,
          icon: Icons.calendar_month_rounded,
          errorText: _err(key),
          onTap: () => _pickDate(key, time: time),
        ),
        if (set)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _change(() => _dates[key] = null),
              child: const Text('Clear'),
            ),
          ),
      ],
    );
  }

  Future<void> _pickImage(String field) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2400,
      imageQuality: 88,
    );
    if (x != null && mounted) _change(() => _files[field] = x.path);
  }

  Future<void> _pickDoc(String field) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path != null && mounted) _change(() => _files[field] = path);
  }

  String _fileName(String p) => p.split(RegExp(r'[\\/]')).last;

  Widget _fileRow(
    String field,
    String label, {
    required bool image,
    String? saved,
  }) {
    final picked = _files[field];
    return AdmSelect(
      label: label,
      value: picked != null
          ? _fileName(picked)
          : (saved != null && saved.isNotEmpty ? 'Saved: $saved' : null),
      icon: image ? Icons.image_rounded : Icons.attach_file_rounded,
      errorText: _err(field),
      onTap: () => image ? _pickImage(field) : _pickDoc(field),
    );
  }

  Map<String, dynamic> get _data {
    String t(String k) => _c[k]!.text.trim();
    final d = <String, dynamic>{
      'name': t('name'),
      'type': _type,
      'audience': _audience,
      'academic_year_id': _year,
      'lifecycle_status': _status,
      'jury_mode': _jury,
      'fee_type': _feeType,
      'is_featured': _featured,
      'show_on_country_profile': _onCountry,
      'show_question_classification': _classification,
      'featured_sort_order': int.tryParse(t('featured_sort_order')) ?? 0,
      'short_description': t('short_description'),
      'promo_video_url': t('promo_video_url'),
      'organised_by': t('organised_by'),
      'supported_by': t('supported_by'),
      'collaboration_with': t('collaboration_with'),
      'remarks': t('remarks'),
      'award_date': t('award_date'),
      for (final k in [..._dateKeys, 'result_date']) k: _dates[k] ?? '',
      'contest_category_ids': _multi['categories']!.keys.toList(),
      'quiz_level_ids': _type == 'quiz'
          ? _multi['levels']!.keys.toList()
          : <int>[],
      'visibility_country_ids': _multi['countries']!.keys.toList(),
      'visibility_state_ids': _multi['states']!.keys.toList(),
      'visibility_city_ids': _multi['cities']!.keys.toList(),
      'visibility_medium_ids': _multi['mediums']!.keys.toList(),
      'contest_fees': _feeType == 'paid'
          ? [
              for (final f in _fees)
                {
                  'country_id': f.country?.id,
                  'board_id': f.board?.id,
                  'base_amount_inr': f.base.text.trim(),
                  'exchange_rate': f.rate.text.trim(),
                  'gst_rate': f.gst.text.trim(),
                },
            ]
          : <Object>[],
    };
    if (!_edit || _scheduleTouched) {
      d['schedule_windows'] = [
        for (final r in _schedule)
          {
            for (final k in const [
              'quiz_level_id',
              'country_id',
              'state_id',
              'board_id',
              'university_id',
              'school_id',
              'college_id',
              'starts_at',
              'ends_at',
            ])
              k: r[k],
          },
      ];
    }
    if (!_edit || _materialsTouched) {
      d['reading_materials'] = [
        for (final r in _materials)
          {
            'existing_id': r['existing_id'],
            'title': r['title'],
            'quiz_level_id': r['quiz_level_id'],
            'external_url': r['external_url'],
          },
      ];
    }
    if (!_edit || _sectionsTouched) {
      d['page_sections'] = [
        for (final r in _sections)
          {
            for (final k in const [
              'heading',
              'kind',
              'placement',
              'body',
              'columns',
              'rows',
              'icon',
            ])
              k: r[k],
          },
      ];
    }
    // Saved semesters stand for every row of a code: only sent when changed.
    if (!_edit || _semDirty) {
      d['visibility_semester_ids'] = _multi['semesters']!.keys.toList();
    }
    // A new contest sends its code; a saved one keeps it unless it is changed.
    if (!_edit || t('code') != asStr(_s['code'])) d['code'] = t('code');
    // Formatted text is only replaced when it was really edited.
    for (final k in _rich) {
      if (!_edit || t(k) != _first[k]) d[k] = _html(t(k));
    }
    return d;
  }

  Map<String, String> _allFiles() {
    final f = {..._files};
    if (!_edit || _materialsTouched) {
      for (var i = 0; i < _materials.length; i++) {
        final p = asStr(_materials[i]['file']);
        if (p != null) f['reading_material_files[$i]'] = p;
      }
    }
    if (!_edit || _sectionsTouched) {
      for (var i = 0; i < _sections.length; i++) {
        final p = asStr(_sections[i]['icon_file']);
        if (p != null) f['page_section_icons[$i]'] = p;
      }
    }
    return f;
  }

  Map<int, String> get _levelNames => _multi['levels']!;

  Future<void> _openSchedule() async {
    final r = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
        builder: (_) => ScheduleEditor(
          rows: _schedule,
          options: widget.options,
          levels: _levelNames,
        ),
      ),
    );
    if (r != null && mounted) {
      _change(() {
        _schedule = r;
        _scheduleTouched = true;
      });
    }
  }

  Future<void> _openMaterials() async {
    final r = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
        builder: (_) => MaterialsEditor(
          rows: _materials,
          levels: _levelNames,
          quiz: _type == 'quiz',
        ),
      ),
    );
    if (r != null && mounted) {
      _change(() {
        _materials = r;
        _materialsTouched = true;
      });
    }
  }

  Future<void> _openSections() async {
    final r = await Navigator.of(context).push<List<Map<String, dynamic>>>(
      MaterialPageRoute(
        builder: (_) => SectionsEditor(
          rows: _sections,
          kinds: _list('page_kinds'),
          placements: _list('page_placements'),
        ),
      ),
    );
    if (r != null && mounted) {
      _change(() {
        _sections = r;
        _sectionsTouched = true;
      });
    }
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
      final m = await ref
          .read(contestsRepoProvider)
          .saveContest(widget.id, _data, _allFiles());
      if (!mounted) return;
      showToast(context, m);
      setState(() => _dirty = false);
      if (_edit) ref.invalidate(contestFormProvider(widget.id!));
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

  String? _check() {
    if (_c['name']!.text.trim().isEmpty) {
      return 'Please enter the contest name.';
    }
    if (_c['code']!.text.trim().isEmpty) return 'Please enter the code.';
    if (_audience.isEmpty) return 'Please select who it is for.';
    if (_multi['categories']!.isEmpty) {
      return 'Please select at least one category.';
    }
    if (_type == 'quiz' && _multi['levels']!.isEmpty) {
      return 'Please select at least one quiz level.';
    }
    if (_feeType == 'paid') {
      for (final f in _fees) {
        if (f.country == null || f.board == null) {
          return 'Each fee needs a country and a board.';
        }
      }
    }
    return null;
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
    if (discard == true && mounted) {
      setState(() => _dirty = false);
      navigator.pop();
    }
  }

  Widget _input(
    String key,
    String label, {
    int lines = 1,
    TextInputType? keyboard,
    TextCapitalization cap = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[key]!,
    lines: lines,
    keyboard: keyboard,
    capitalization: cap,
    errorText: _err(key),
    onChanged: (_) {
      if (!_dirty || _errors.containsKey(key)) {
        _change(() => _errors.remove(key));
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

  Widget _many(String title, String key, String optionsKey, {String? error}) =>
      AdmSelect(
        label: title,
        value: _multi[key]!.isEmpty ? null : _summary(key),
        errorText: error,
        onTap: () => _pickMany(title, key, optionsKey),
      );

  Widget _feeRow(int i) {
    final f = _fees[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: Adm.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text('Fee ${i + 1}', style: AdmText.title())),
                  IconButton(
                    tooltip: 'Remove fee',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Adm.bad,
                    ),
                    onPressed: () => _change(() => _fees.removeAt(i).dispose()),
                  ),
                ],
              ),
              AdmSelect(
                label: 'Country',
                value: f.country?.text,
                onTap: () async {
                  final o = await _pickOne(
                    'Country',
                    'countries',
                    selected: f.country?.id,
                  );
                  if (o != null && mounted) {
                    _change(() {
                      if (f.country?.id != o.id) f.board = null;
                      f.country = o;
                    });
                  }
                },
              ),
              AdmSelect(
                label: 'Board',
                value: f.board?.text,
                onTap: f.country == null
                    ? null
                    : () async {
                        final o = await _pickOne(
                          'Board',
                          'boards',
                          selected: f.board?.id,
                          where: (b) => asInt(b['country_id']) == f.country!.id,
                        );
                        if (o != null && mounted) _change(() => f.board = o);
                      },
              ),
              AdmInput(
                label: 'Amount (INR)',
                controller: f.base,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _change(() {}),
              ),
              AdmInput(
                label: 'Exchange rate',
                controller: f.rate,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _change(() {}),
              ),
              AdmInput(
                label: 'GST % (optional)',
                controller: f.gst,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _change(() {}),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switch(String title, String sub, bool v, ValueChanged<bool> set) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: AdmText.body()),
        subtitle: Text(sub, style: AdmText.small()),
        value: v,
        onChanged: (x) => _change(() => set(x)),
      );

  @override
  Widget build(BuildContext context) {
    final yearName = _list('academic_years')
        .where((y) => asInt(y['id']) == _year)
        .map((y) => asStr(y['name']))
        .firstOrNull;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: _edit ? 'Save changes' : 'Add contest',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: _edit ? 'Edit contest' : 'Add contest',
              subtitle: _edit ? asStr(_s['name']) : null,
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
                    _section('Basics', Icons.emoji_events_rounded, [
                      _input(
                        'name',
                        'Contest name',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'code',
                        'Code (e.g. NATIONAL-GK-2026)',
                        cap: TextCapitalization.characters,
                      ),
                      AdmSelect(
                        label: 'Type',
                        value: _label('types', _type),
                        onTap: () =>
                            _pickKey('Type', 'types', _type, (v) => _type = v),
                      ),
                      AdmSelect(
                        label: 'For',
                        value: _audience.isEmpty
                            ? null
                            : _label('audiences', _audience),
                        errorText: _err('audience'),
                        onTap: () => _pickKey(
                          'For',
                          'audiences',
                          _audience,
                          (v) => _audience = v,
                        ),
                      ),
                      AdmSelect(
                        label: 'Academic year',
                        value: yearName,
                        onTap: () async {
                          final o = await _pickOne(
                            'Academic year',
                            'academic_years',
                            selected: _year,
                          );
                          if (o != null && mounted) _change(() => _year = o.id);
                        },
                      ),
                      AdmSelect(
                        label: 'Status',
                        value: _label('lifecycle', _status),
                        onTap: () => _pickKey(
                          'Status',
                          'lifecycle',
                          _status,
                          (v) => _status = v,
                        ),
                      ),
                      AdmSelect(
                        label: 'Jury',
                        value: _label('jury_modes', _jury),
                        onTap: () => _pickKey(
                          'Jury',
                          'jury_modes',
                          _jury,
                          (v) => _jury = v,
                        ),
                      ),
                    ]),
                    _section('Categories and levels', Icons.category_rounded, [
                      _many(
                        'Contest categories',
                        'categories',
                        'categories',
                        error: _err('contest_category_ids'),
                      ),
                      if (_type == 'quiz')
                        _many(
                          'Quiz levels',
                          'levels',
                          'quiz_levels',
                          error: _err('quiz_level_ids'),
                        ),
                      if (_err('contest_category_ranges') != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            _err('contest_category_ranges')!,
                            style: AdmText.small(Adm.bad),
                          ),
                        ),
                    ]),
                    _section('Dates', Icons.event_rounded, [
                      _dateField('registration_start_at', 'Registration opens'),
                      _dateField('registration_end_at', 'Registration closes'),
                      _dateField('contest_start_at', 'Contest starts'),
                      _dateField('contest_end_at', 'Contest ends'),
                      _dateField('result_date', 'Result date', time: false),
                      _input('award_date', 'Award date (text)'),
                    ]),
                    _section('Fee', Icons.payments_rounded, [
                      AdmSelect(
                        label: 'Fee type',
                        value: _label('fee_types', _feeType),
                        onTap: () => _pickKey(
                          'Fee type',
                          'fee_types',
                          _feeType,
                          (v) => _feeType = v,
                        ),
                      ),
                      if (_feeType == 'paid') ...[
                        for (var i = 0; i < _fees.length; i++) _feeRow(i),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: AdmButton(
                            label: 'Add fee',
                            onPressed: () => _change(() => _fees.add(_Fee())),
                          ),
                        ),
                      ],
                    ]),
                    _section('Who can see it', Icons.public_rounded, [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Leave empty to show it everywhere.',
                          style: AdmText.small(),
                        ),
                      ),
                      _many('Countries', 'countries', 'countries'),
                      _many('States', 'states', 'states'),
                      _many('Cities', 'cities', 'cities'),
                      _many('Mediums', 'mediums', 'mediums'),
                      _many('Semesters', 'semesters', 'semesters'),
                    ]),
                    _section('About', Icons.notes_rounded, [
                      _input(
                        'short_description',
                        'Short description',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'description',
                        'Description',
                        lines: 6,
                        cap: TextCapitalization.sentences,
                      ),
                      _input(
                        'student_instructions',
                        'Student instructions',
                        lines: 6,
                        cap: TextCapitalization.sentences,
                      ),
                      if (_edit)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Description and instructions show as plain text here. They are replaced only if you change them.',
                            style: AdmText.small(),
                          ),
                        ),
                      _input(
                        'promo_video_url',
                        'Promo video (YouTube or Vimeo link)',
                        keyboard: TextInputType.url,
                      ),
                      _input(
                        'organised_by',
                        'Organised by',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'supported_by',
                        'Supported by',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'collaboration_with',
                        'In collaboration with',
                        cap: TextCapitalization.words,
                      ),
                      _input(
                        'remarks',
                        'Remarks',
                        lines: 2,
                        cap: TextCapitalization.sentences,
                      ),
                    ]),
                    _section(
                      'More on the contest page',
                      Icons.dashboard_customize_rounded,
                      [
                        AdmRow(
                          icon: Icons.schedule_rounded,
                          title: 'Schedule windows',
                          subtitle: '${_schedule.length} set',
                          onTap: _openSchedule,
                        ),
                        AdmRow(
                          icon: Icons.menu_book_rounded,
                          title: 'Reading materials',
                          subtitle: '${_materials.length} added',
                          onTap: _openMaterials,
                        ),
                        AdmRow(
                          icon: Icons.view_agenda_rounded,
                          title: 'Page sections',
                          subtitle: '${_sections.length} added',
                          onTap: _openSections,
                        ),
                      ],
                    ),
                    _section(
                      'Pictures and files',
                      Icons.photo_library_rounded,
                      [
                        _fileRow('banner_image', 'Banner picture', image: true),
                        _fileRow(
                          'details_banner_image',
                          'Details page banner',
                          image: true,
                        ),
                        _fileRow(
                          'organiser_logo',
                          'Organiser logo',
                          image: true,
                        ),
                        _fileRow(
                          'supported_by_logo',
                          'Supporter logo',
                          image: true,
                        ),
                        _fileRow(
                          'collaboration_logo',
                          'Collaboration logo',
                          image: true,
                        ),
                        _fileRow(
                          'brochure',
                          'Brochure',
                          image: false,
                          saved: asStr(_s['brochure_name']),
                        ),
                        _fileRow(
                          'exam_rules',
                          'Exam rules',
                          image: false,
                          saved: asStr(_s['exam_rules_name']),
                        ),
                        if (_type == 'essay')
                          _fileRow(
                            'essay_form',
                            'Essay form',
                            image: false,
                            saved: asStr(_s['essay_form_name']),
                          ),
                      ],
                    ),
                    _section('Other', Icons.tune_rounded, [
                      _switch(
                        'Featured',
                        'Show it in the featured list.',
                        _featured,
                        (v) => _featured = v,
                      ),
                      _input(
                        'featured_sort_order',
                        'Featured order',
                        keyboard: TextInputType.number,
                      ),
                      _switch(
                        'Show on country page',
                        'List it on the country profile.',
                        _onCountry,
                        (v) => _onCountry = v,
                      ),
                      _switch(
                        'Show question classification',
                        'Students see each question\'s subject and level.',
                        _classification,
                        (v) => _classification = v,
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

/// Tick many from a list (searchable). Returns id -> name.
class _MultiSheet extends StatefulWidget {
  const _MultiSheet({
    required this.title,
    required this.selected,
    required this.load,
    required this.needsSearch,
  });
  final String title;
  final Map<int, String> selected;
  final Future<List<Opt>> Function(String q) load;
  final bool needsSearch;

  @override
  State<_MultiSheet> createState() => _MultiState();
}

class _MultiState extends State<_MultiSheet> {
  late final Map<int, String> _on = {...widget.selected};
  List<Opt>? _items;
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  Future<void> _load(String q) async {
    try {
      final r = await widget.load(q);
      if (mounted) setState(() => _items = r);
    } on Object {
      if (mounted) setState(() => _items = const []);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title, style: AdmText.title())),
                  TextButton(
                    onPressed: () => Navigator.pop(context, _on),
                    child: Text('Done (${_on.length})'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) {
                  _typing?.cancel();
                  _typing = Timer(
                    const Duration(milliseconds: 350),
                    () => _load(v.trim()),
                  );
                },
                decoration: InputDecoration(
                  hintText: widget.needsSearch
                      ? 'Type to search (2+ letters)'
                      : 'Search',
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
            ),
            Flexible(
              child: _items == null
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: AdmLoading(),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final o in _items!)
                          CheckboxListTile(
                            value: _on.containsKey(o.id),
                            title: Text(o.text, style: AdmText.body()),
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                _on[o.id] = o.text;
                              } else {
                                _on.remove(o.id);
                              }
                            }),
                          ),
                        if (_items!.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                widget.needsSearch
                                    ? 'Type to search.'
                                    : 'Nothing found.',
                                style: AdmText.small(),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
