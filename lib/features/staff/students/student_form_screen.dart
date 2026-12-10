import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'students_data.dart';

/// Add a student, or edit one when [id] is given: the website's student form.
/// The rules and error messages are the server's own.
class StudentFormScreen extends ConsumerWidget {
  const StudentFormScreen({super.key, this.id});
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(studentFormOptionsProvider);
    final saved = id == null ? null : ref.watch(studentFormDataProvider(id!));
    final o = options.value;
    final d = saved?.value;
    if (o != null && (id == null || d != null)) {
      return _Form(id: id, options: o, data: d ?? const StudentFormData());
    }
    final failed = options.hasError ? options : saved;
    return Scaffold(
      appBar: AppBar(title: Text(id == null ? 'Add student' : 'Edit student')),
      body: AsyncView<Object>(
        value: failed != null && failed.hasError
            ? AsyncError(failed.error!, StackTrace.current)
            : const AsyncLoading(),
        data: (_) => const SizedBox(),
        errorText: 'Could not open the form.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () {
          ref.invalidate(studentFormOptionsProvider);
          if (id != null) ref.invalidate(studentFormDataProvider(id!));
        },
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.id, required this.options, required this.data});
  final int? id;
  final StudentFormOptions options;
  final StudentFormData data;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  static const _texts = [
    'name',
    'email',
    'phone',
    'whatsapp',
    'address',
    'pincode',
    'password',
    'password_confirmation',
  ];
  static const _choices = [
    'school',
    'board',
    'medium',
    'grade',
    'college',
    'university',
    'degree_level',
    'degree',
    'major',
    'semester',
    'country',
    'state',
    'city',
  ];

  /// Changing one clears what depends on it.
  static const _children = <String, List<String>>{
    'board': ['medium', 'grade'],
    'medium': ['grade'],
    'college': ['university', 'degree_level', 'degree', 'major', 'semester'],
    'degree_level': ['degree', 'major', 'semester'],
    'degree': ['major', 'semester'],
    'major': ['semester'],
    'country': ['state', 'city'],
    'state': ['city'],
  };

  late final Map<String, TextEditingController> _c = {
    for (final f in _texts) f: TextEditingController(text: widget.data.text(f)),
  };
  late final Map<String, Opt?> _sel = {for (final k in _choices) k: _saved(k)};

  late String _track = widget.data.text('student_track').isNotEmpty
      ? widget.data.text('student_track')
      : widget.options.scope == 'college'
      ? 'college'
      : 'school';
  late String? _gender = widget.data.text('gender').isEmpty
      ? null
      : widget.data.text('gender');
  late DateTime? _dob = DateTime.tryParse(widget.data.text('date_of_birth'));
  late bool _active = widget.data.number('status') != 0;

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _adding => widget.id == null;
  bool get _school => _track == 'school';

  Opt? _saved(String key) {
    final v = widget.data.choice(key);
    return v == null ? null : Opt(v.$1, v.$2);
  }

  @override
  void initState() {
    super.initState();
    // With only one campus there is nothing to choose.
    if (_adding) {
      if (widget.options.schools.length == 1) {
        final s = widget.options.schools.first;
        _sel['school'] = Opt(s.id, s.name);
      }
      if (widget.options.colleges.length == 1) {
        _setCollege(widget.options.colleges.first);
      }
    }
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
    f();
  });

  void _set(String key, Opt o) => _change(() {
    if (_sel[key]?.id != o.id || o.id == PickerSheet.otherId) {
      for (final child in _children[key] ?? const <String>[]) {
        _sel[child] = null;
      }
    }
    _sel[key] = o;
    _errors.remove('${key}_id');
  });

  void _setCollege(CampusOption c) {
    _sel['college'] = Opt(c.id, c.name);
    final name = c.universityName ?? '';
    _sel['university'] = c.universityId != null
        ? Opt(c.universityId!, name.isEmpty ? 'University' : name)
        : null;
  }

  /// A list the person picks from: [load] gets what they typed.
  Future<void> _pick(
    String key,
    String title,
    Future<List<Opt>> Function(String q) load, {
    bool search = false,
    bool other = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: search,
        allowOther: other,
        selectedId: _sel[key]?.id,
        load: load,
      ),
    );
    if (o == null || !mounted) return;
    if (key == 'college') {
      final c = widget.options.colleges.firstWhere((c) => c.id == o.id);
      _set(key, o);
      _change(() => _setCollege(c));
    } else {
      _set(key, o);
    }
  }

  Future<List<Opt>> _masters(
    String path,
    Map<String, dynamic> query,
    String q, {
    Map<String, dynamic>? fallback,
  }) async {
    final repo = ref.read(profileRepoProvider);
    final search = {if (q.isNotEmpty) 'q': q};
    var list = await repo.options(path, {...query, ...search});
    if (list.isEmpty && fallback != null) {
      list = await repo.options(path, {...fallback, ...search});
    }
    // These lists come whole: the server does not search them itself.
    final here = const {'boards', 'countries', 'states'}.contains(path);
    final typed = q.toLowerCase();
    return [
      for (final o in list)
        if (!here || o.text.toLowerCase().contains(typed))
          // Common lists add "— board" or "· 3 universities" after the name.
          Opt(o.id, o.text.split(' — ').first.split(' · ').first),
    ];
  }

  Widget _list(
    String key,
    String label,
    String path,
    Map<String, dynamic> query, {
    bool ready = true,
    bool search = false,
    bool other = false,
    Map<String, dynamic>? fallback,
  }) => AdmSelect(
    label: label,
    value: _sel[key]?.text,
    errorText: _error('${key}_id') ?? _error('${key}_other_name'),
    onTap: ready
        ? () => _pick(
            key,
            label,
            (q) => _masters(path, query, q, fallback: fallback),
            search: search,
            other: other,
          )
        : null,
  );

  Widget _campus(String key, String label, List<CampusOption> campuses) =>
      AdmSelect(
        label: label,
        value: _sel[key]?.text,
        waiting: 'No $key is linked to you',
        errorText: _error('${key}_id'),
        onTap: campuses.isEmpty
            ? null
            : () => _pick(
                key,
                label,
                (q) async => [
                  for (final c in campuses)
                    if (c.name.toLowerCase().contains(q.toLowerCase()))
                      Opt(c.id, c.name),
                ],
                search: campuses.length > 8,
              ),
      );

  String? _error(String field) => _errors[field]?.first;

  /// `<key>_id`, or `<key>_other_name` for something typed by hand.
  Map<String, dynamic> _value(String key) {
    final o = _sel[key];
    return o != null && o.id == PickerSheet.otherId
        ? {'${key}_id': null, '${key}_other_name': o.text}
        : {'${key}_id': o?.id};
  }

  Map<String, dynamic> get _body {
    String text(String f) => _c[f]!.text.trim();
    return {
      'name': text('name'),
      'email': text('email'),
      'phone': text('phone'),
      'whatsapp': text('whatsapp'),
      'gender': _gender,
      'date_of_birth': _dob == null
          ? null
          : DateFormat('yyyy-MM-dd').format(_dob!),
      'student_track': _track,
      for (final k
          in _school
              ? const ['school', 'board', 'medium', 'grade']
              : const [
                  'college',
                  'university',
                  'degree_level',
                  'degree',
                  'major',
                  'semester',
                ])
        ..._value(k),
      for (final k in const ['country', 'state', 'city']) ..._value(k),
      'address': text('address'),
      'pincode': text('pincode'),
      'status': _active ? 1 : 0,
      if (_adding) ...{
        'password': _c['password']!.text,
        'password_confirmation': _c['password_confirmation']!.text,
      },
    };
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _errors = {};
      _note = null;
    });
    try {
      final message = await ref
          .read(studentsRepoProvider)
          .save(widget.id, _body);
      if (!mounted) return;
      if (!_adding) ref.invalidate(studentFormDataProvider(widget.id!));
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
    String field,
    String label, {
    TextInputType? keyboard,
    int? digits,
    bool obscure = false,
    int lines = 1,
    String? helper,
    TextCapitalization capitalization = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[field]!,
    keyboard: keyboard,
    digits: digits,
    obscure: obscure,
    lines: lines,
    helper: helper,
    capitalization: capitalization,
    errorText: _error(field),
    onChanged: (_) {
      if (!_dirty || _errors.containsKey(field)) {
        _change(() => _errors.remove(field));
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
                Semantics(
                  header: true,
                  child: Text(title, style: AdmText.title()),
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
    int? id(String k) => _sel[k]?.id;
    bool real(String k) => (id(k) ?? 0) > 0;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: _adding ? 'Add student' : 'Save changes',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: _adding ? 'Add student' : 'Edit student',
              subtitle: _adding
                  ? 'A new account for your campus'
                  : widget.data.text('name'),
              leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              bottom: 14,
            ),
            // Built in full, so no field loses its place while scrolling.
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _section('Account', Icons.person_rounded, [
                      _input(
                        'name',
                        'Full name',
                        capitalization: TextCapitalization.words,
                      ),
                      _input(
                        'email',
                        'Email',
                        keyboard: TextInputType.emailAddress,
                      ),
                      _input('phone', 'Mobile (10 digits)', digits: 10),
                      _input('whatsapp', 'WhatsApp (10 digits)', digits: 10),
                      if (_adding) ...[
                        _input('password', 'Password', obscure: true),
                        _input(
                          'password_confirmation',
                          'Confirm password',
                          obscure: true,
                        ),
                      ],
                    ]),
                    _section('Campus & class', Icons.school_rounded, [
                      if (widget.options.scope == 'any')
                        AdmLabelled(
                          label: 'Track',
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                value: 'school',
                                label: Text('School'),
                              ),
                              ButtonSegment(
                                value: 'college',
                                label: Text('College'),
                              ),
                            ],
                            selected: {_track},
                            onSelectionChanged: (s) =>
                                _change(() => _track = s.first),
                          ),
                        ),
                      if (_school) ...[
                        _campus('school', 'School', widget.options.schools),
                        _list(
                          'board',
                          'Board',
                          'boards',
                          const {},
                          search: true,
                          other: true,
                        ),
                        _list(
                          'medium',
                          'Medium',
                          'mediums',
                          // The board's own mediums; a typed-in board gets the
                          // common ones.
                          real('board')
                              ? {'board_id': id('board')}
                              : const {'common': 1},
                          ready: id('board') != null,
                          fallback: const {'common': 1},
                        ),
                        _list(
                          'grade',
                          'Class / Grade',
                          'grades',
                          real('board')
                              ? {
                                  'board_id': id('board'),
                                  'medium_id': id('medium'),
                                }
                              : {'common': 1, 'medium_id': id('medium')},
                          ready: id('board') != null && real('medium'),
                        ),
                      ] else ...[
                        _campus('college', 'College', widget.options.colleges),
                        _list(
                          'university',
                          'University',
                          'universities',
                          const {},
                          search: true,
                          other: true,
                        ),
                        _list(
                          'degree_level',
                          'Degree level',
                          'degree-levels',
                          {'college_id': id('college')},
                          ready: real('college'),
                          fallback: const {'common': 1},
                        ),
                        _list('degree', 'Degree', 'degrees', {
                          'degree_level_id': id('degree_level'),
                          'college_id': id('college'),
                          'include_id': ?widget.data.number('degree_id'),
                        }, ready: real('degree_level')),
                        _list('major', 'Major', 'majors', {
                          'degree_id': id('degree'),
                          'include_id': ?widget.data.number('major_id'),
                        }, ready: real('degree')),
                        _list('semester', 'Semester', 'semesters', {
                          'major_id': id('major'),
                          'degree_id': id('degree'),
                        }, ready: real('major')),
                      ],
                    ]),
                    _section('Address', Icons.place_rounded, [
                      _list(
                        'country',
                        'Country',
                        'countries',
                        const {},
                        search: true,
                      ),
                      _list(
                        'state',
                        'State',
                        'states',
                        {'country_id': id('country')},
                        ready: real('country'),
                        search: true,
                      ),
                      _list(
                        'city',
                        'City',
                        'cities',
                        {'state_id': id('state')},
                        ready: real('state'),
                        search: true,
                      ),
                      _input(
                        'address',
                        'Address',
                        lines: 2,
                        capitalization: TextCapitalization.sentences,
                      ),
                      _input('pincode', 'Pincode (6 digits)', digits: 6),
                    ]),
                    _section('Other', Icons.tune_rounded, [
                      AdmLabelled(
                        label: 'Gender (optional)',
                        child: Wrap(
                          spacing: 8,
                          children: [
                            for (final g in const [
                              ('female', 'Female'),
                              ('male', 'Male'),
                              ('other', 'Other'),
                            ])
                              ChoiceChip(
                                label: Text(g.$2),
                                selected: _gender == g.$1,
                                onSelected: (on) =>
                                    _change(() => _gender = on ? g.$1 : null),
                              ),
                          ],
                        ),
                      ),
                      AdmSelect(
                        label: 'Date of birth (optional)',
                        value: _dob == null
                            ? null
                            : DateFormat('d MMM y').format(_dob!),
                        icon: Icons.calendar_today_outlined,
                        errorText: _error('date_of_birth'),
                        onTap: () async {
                          final now = DateTime.now();
                          final d = await showDatePicker(
                            context: context,
                            initialDate: _dob ?? DateTime(now.year - 12),
                            firstDate: DateTime(1950),
                            lastDate: now,
                          );
                          if (d != null && mounted) _change(() => _dob = d);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Active account', style: AdmText.strong()),
                        subtitle: Text(
                          'Turn off to stop this student signing in.',
                          style: AdmText.small(),
                        ),
                        value: _active,
                        onChanged: (v) => _change(() => _active = v),
                      ),
                      const SizedBox(height: 8),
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
