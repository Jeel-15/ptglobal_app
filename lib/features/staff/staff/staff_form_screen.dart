import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/util/class_label.dart';
import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'staff_data.dart';

/// Add a staff member to [campus], or edit one ([member]): the website's Staff
/// form. The role decides which extra fields show, and the rules and error
/// messages are the server's own.
class StaffFormScreen extends ConsumerWidget {
  const StaffFormScreen({super.key, this.campus, this.member})
    : assert(campus != null || member != null);
  final ConsoleCampus? campus;
  final StaffKey? member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = campus == null
        ? null
        : ref.watch(staffRolesProvider(campus!));
    final saved = member == null
        ? null
        : ref.watch(staffFormDataProvider(member!));
    final ready = campus != null ? roles!.value != null : saved!.value != null;
    if (ready) {
      return _Form(
        campus: campus,
        member: member,
        roles: roles?.value ?? const [],
        data: saved?.value,
      );
    }
    final failed = campus != null ? roles! : saved!;
    return Scaffold(
      appBar: AppBar(title: Text(member == null ? 'Add staff' : 'Edit staff')),
      body: AsyncView<Object>(
        value: failed.hasError
            ? AsyncError(failed.error!, StackTrace.current)
            : const AsyncLoading(),
        data: (_) => const SizedBox(),
        errorText: 'Could not open the form.',
        loading: const Padding(
          padding: EdgeInsets.all(16),
          child: AdmLoading(),
        ),
        onRetry: () {
          if (campus != null) ref.invalidate(staffRolesProvider(campus!));
          if (member != null) ref.invalidate(staffFormDataProvider(member!));
        },
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({
    required this.campus,
    required this.member,
    required this.roles,
    required this.data,
  });
  final ConsoleCampus? campus;
  final StaffKey? member;
  final List<RoleOption> roles;
  final StaffFormData? data;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _name = TextEditingController(text: widget.data?.name);
  late final _email = TextEditingController(text: widget.data?.email);
  late final _phone = TextEditingController(text: widget.data?.phone);
  final _password = TextEditingController();

  /// One box per field of the chosen role, kept by the field's key.
  final _fieldText = <String, TextEditingController>{};
  final _multi = <String, List<String>>{};

  RoleSchema _schema = const RoleSchema();
  Pick? _role;
  late bool _active = widget.data?.active ?? true;

  Pick? _board;
  Pick? _medium;
  List<Pick> _grades = [];
  Pick? _degreeLevel;
  Pick? _degree;
  Pick? _major;
  List<Pick> _semesters = [];

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;
  bool _loadingSchema = false;

  bool get _adding => widget.member == null;
  String get _scope => widget.campus?.type ?? widget.member!.type;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    if (d != null) {
      _schema = d.schema;
      _role = (id: d.roleId, text: _roleName(d.roleId));
      _board = d.board;
      _medium = d.medium;
      _grades = [...d.grades];
      _degreeLevel = d.degreeLevel;
      _degree = d.degree;
      _major = d.major;
      _semesters = [...d.semesters];
      _buildFields(d.values);
    }
  }

  String _roleName(int id) {
    for (final r in widget.roles) {
      if (r.id == id) return r.name;
    }
    return 'Current role';
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, ..._fieldText.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _change(VoidCallback f) => setState(() {
    _dirty = true;
    _note = null;
    f();
  });

  /// The server names a role field by its key ("fields.designation"); the
  /// person knows it by its label.
  String _plain(String message) {
    var m = message;
    for (final f in _schema.fields) {
      m = m.replaceAll('fields.${f.key}', f.label.toLowerCase());
    }
    return m
        .replaceAll('The phone field', 'The Mobile field')
        .replaceAll('The name field', 'The Full name field')
        .replaceAll('teaching_scope.grade_ids', 'classes taught')
        .replaceAll('teaching_scope.semester_ids', 'semesters taught')
        .replaceAll('teaching_scope.medium_id', 'medium')
        .replaceAll('teaching_scope.major_id', 'major');
  }

  /// Boxes for the role's fields. Values typed for a field of the same key
  /// stay when the role changes.
  void _buildFields(Map<String, dynamic> saved) {
    final keep = {for (final e in _fieldText.entries) e.key: e.value.text};
    for (final c in _fieldText.values) {
      c.dispose();
    }
    _fieldText.clear();
    _multi.clear();
    for (final f in _schema.fields) {
      final v = saved[f.key];
      if (f.type == 'multiselect') {
        _multi[f.key] = [
          if (v is List)
            for (final x in v) '$x',
        ];
      } else {
        _fieldText[f.key] = TextEditingController(
          text: keep[f.key] ?? (v == null ? '' : '$v'),
        );
      }
    }
  }

  Future<void> _chooseRole() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: 'Role',
        search: widget.roles.length > 8,
        selectedId: _role?.id,
        load: (q) async => [
          for (final r in widget.roles)
            if (r.name.toLowerCase().contains(q.toLowerCase()))
              Opt(r.id, r.name),
        ],
      ),
    );
    if (o == null || !mounted || o.id == _role?.id) return;
    setState(() => _loadingSchema = true);
    try {
      final schema = await ref.read(staffRepoProvider).schema(o.id, _scope);
      if (!mounted) return;
      _change(() {
        _role = (id: o.id, text: o.text);
        _schema = schema;
        _errors = {};
        _buildFields(const {});
        if (schema.teaching == null) {
          _board = _medium = _degreeLevel = _degree = _major = null;
          _grades = [];
          _semesters = [];
        }
      });
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => _loadingSchema = false);
    }
  }

  Future<List<Opt>> _masters(
    String path,
    Map<String, dynamic> query,
    String q,
  ) async {
    final list = await ref.read(profileRepoProvider).options(path, {
      ...query,
      if (q.isNotEmpty) 'q': q,
    });
    final here = path == 'boards';
    return [
      for (final o in list)
        if (!here || o.text.toLowerCase().contains(q.toLowerCase()))
          Opt(
            o.id,
            path == 'grades'
                ? classLabel(o.text)
                : o.text.split(' — ').first.split(' · ').first,
          ),
    ];
  }

  Future<Pick?> _single(
    String title,
    Pick? current,
    Future<List<Opt>> Function(String q) load, {
    bool search = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: search,
        selectedId: current?.id,
        load: load,
      ),
    );
    return o == null ? null : (id: o.id, text: o.text);
  }

  Future<List<Pick>?> _many(
    String title,
    List<Pick> current,
    Future<List<Opt>> Function(String q) load,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet<List<Pick>>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          MultiPickSheet(title: title, current: current, load: load),
    );
  }

  String? _error(String field) => _errors[field]?.first;

  Map<String, dynamic> get _body {
    final fields = <String, dynamic>{
      for (final f in _schema.fields)
        f.key: f.type == 'multiselect'
            ? _multi[f.key]
            : _fieldText[f.key]!.text.trim(),
    };
    final teaching = switch (_schema.teaching) {
      'school' => {
        'board_id': _board?.id,
        'medium_id': _medium?.id,
        'grade_ids': [for (final g in _grades) g.id],
      },
      'college' => {
        'degree_level_id': _degreeLevel?.id,
        'degree_id': _degree?.id,
        'major_id': _major?.id,
        'semester_ids': [for (final s in _semesters) s.id],
      },
      _ => null,
    };
    final c = widget.campus;
    return {
      if (c != null) ...{
        'scope': c.type,
        if (c.type == 'college') 'college_id': c.id else 'school_id': c.id,
      },
      'role_id': _role?.id,
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'status': _active ? 1 : 0,
      if (_password.text.isNotEmpty) 'password': _password.text,
      'fields': fields,
      'teaching_scope': ?teaching,
    };
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (_role == null) {
      setState(
        () => _errors = {
          'role_id': ['Choose a role.'],
        },
      );
      return;
    }
    setState(() {
      _busy = true;
      _errors = {};
      _note = null;
    });
    try {
      final message = await ref
          .read(staffRepoProvider)
          .save(widget.member, _body);
      if (!mounted) return;
      if (widget.member != null) {
        ref.invalidate(staffFormDataProvider(widget.member!));
        ref.invalidate(staffDetailProvider(widget.member!));
      }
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
        _errors = {
          for (final x in e.errors.entries)
            x.key: [for (final m in x.value) _plain(m)],
        };
        _note = _plain(first ?? e.friendly);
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
    String errorKey,
    String label,
    TextEditingController c, {
    TextInputType? keyboard,
    int? digits,
    bool obscure = false,
    int lines = 1,
    String? helper,
    String? hint,
    TextCapitalization capitalization = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: c,
    keyboard: keyboard,
    digits: digits,
    obscure: obscure,
    lines: lines,
    helper: helper,
    hint: hint,
    capitalization: capitalization,
    errorText: _error(errorKey),
    onChanged: (_) {
      if (!_dirty || _errors.containsKey(errorKey)) {
        _change(() => _errors.remove(errorKey));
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

  /// One of the role's own fields, by its type.
  Widget _roleField(RoleField f) {
    final err = 'fields.${f.key}';
    final label = f.required ? f.label : '${f.label} (optional)';
    switch (f.type) {
      case 'textarea':
        return _input(
          err,
          label,
          _fieldText[f.key]!,
          lines: 3,
          hint: f.placeholder,
          capitalization: TextCapitalization.sentences,
        );
      case 'email':
        return _input(
          err,
          label,
          _fieldText[f.key]!,
          keyboard: TextInputType.emailAddress,
          hint: f.placeholder,
        );
      case 'number':
        return _input(
          err,
          label,
          _fieldText[f.key]!,
          keyboard: TextInputType.number,
          hint: f.placeholder,
        );
      case 'date':
        final c = _fieldText[f.key]!;
        final date = DateTime.tryParse(c.text);
        return AdmSelect(
          label: label,
          value: date == null ? null : DateFormat('d MMM y').format(date),
          icon: Icons.calendar_today_outlined,
          errorText: _error(err),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: date ?? now,
              firstDate: DateTime(1950),
              lastDate: DateTime(now.year + 10),
            );
            if (d != null && mounted) {
              _change(() => c.text = DateFormat('yyyy-MM-dd').format(d));
            }
          },
        );
      case 'select':
        final c = _fieldText[f.key]!;
        return AdmSelect(
          label: label,
          value: c.text.isEmpty ? null : c.text,
          errorText: _error(err),
          onTap: () async {
            final o = await _single(
              f.label,
              null,
              (q) async => [
                for (final (i, v) in f.options.indexed)
                  if (v.toLowerCase().contains(q.toLowerCase())) Opt(i + 1, v),
              ],
            );
            if (o != null && mounted) _change(() => c.text = o.text);
          },
        );
      case 'multiselect':
        final chosen = _multi[f.key]!;
        return AdmLabelled(
          label: label,
          child: Wrap(
            spacing: 8,
            children: [
              for (final o in f.options)
                FilterChip(
                  label: Text(o),
                  selected: chosen.contains(o),
                  onSelected: (on) =>
                      _change(() => on ? chosen.add(o) : chosen.remove(o)),
                ),
            ],
          ),
        );
      default:
        return _input(
          err,
          label,
          _fieldText[f.key]!,
          hint: f.placeholder,
          capitalization: TextCapitalization.sentences,
        );
    }
  }

  Widget _picker(
    String label,
    Pick? value,
    Future<List<Opt>> Function(String q) load,
    ValueChanged<Pick> onPick, {
    bool ready = true,
    String? error,
    bool search = false,
  }) => AdmSelect(
    label: label,
    value: value?.text,
    errorText: error,
    onTap: ready
        ? () async {
            final p = await _single(label, value, load, search: search);
            if (p != null && mounted) _change(() => onPick(p));
          }
        : null,
  );

  Widget _manyPicker(
    String label,
    List<Pick> value,
    Future<List<Opt>> Function(String q) load,
    ValueChanged<List<Pick>> onPick, {
    bool ready = true,
    String? error,
  }) => AdmSelect(
    label: label,
    value: value.isEmpty ? null : value.map((p) => p.text).join(', '),
    errorText: error,
    onTap: ready
        ? () async {
            final p = await _many(label, value, load);
            if (p != null && mounted) _change(() => onPick(p));
          }
        : null,
  );

  List<Widget> _teaching() {
    final required = _schema.teachingRequired;
    if (_schema.teaching == 'school') {
      return [
        _picker('Board', _board, (q) => _masters('boards', const {}, q), (p) {
          if (_board?.id != p.id) {
            _medium = null;
            _grades = [];
          }
          _board = p;
        }, search: true),
        _picker(
          'Medium',
          _medium,
          (q) => _masters('mediums', {'board_id': _board?.id}, q),
          (p) {
            if (_medium?.id != p.id) _grades = [];
            _medium = p;
          },
          ready: _board != null,
          error: _error('teaching_scope.medium_id'),
        ),
        _manyPicker(
          required ? 'Classes taught' : 'Classes taught (optional)',
          _grades,
          (q) => _masters('grades', {
            'board_id': _board?.id,
            'medium_id': _medium?.id,
          }, q),
          (p) => _grades = p,
          ready: _board != null && _medium != null,
          error: _error('teaching_scope.grade_ids'),
        ),
      ];
    }
    final collegeId = widget.campus?.id ?? widget.data?.campusId ?? 0;
    return [
      _picker(
        'Degree level',
        _degreeLevel,
        (q) => _masters('degree-levels', {'college_id': collegeId}, q),
        (p) {
          if (_degreeLevel?.id != p.id) {
            _degree = _major = null;
            _semesters = [];
          }
          _degreeLevel = p;
        },
      ),
      _picker(
        'Degree',
        _degree,
        (q) => _masters('degrees', {
          'degree_level_id': _degreeLevel?.id,
          'college_id': collegeId,
        }, q),
        (p) {
          if (_degree?.id != p.id) {
            _major = null;
            _semesters = [];
          }
          _degree = p;
        },
        ready: _degreeLevel != null,
      ),
      _picker(
        'Major',
        _major,
        (q) => _masters('majors', {'degree_id': _degree?.id}, q),
        (p) {
          if (_major?.id != p.id) _semesters = [];
          _major = p;
        },
        ready: _degree != null,
        error: _error('teaching_scope.major_id'),
      ),
      _manyPicker(
        required ? 'Semesters taught' : 'Semesters taught (optional)',
        _semesters,
        (q) => _masters('semesters', {
          'major_id': _major?.id,
          'degree_id': _degree?.id,
        }, q),
        (p) => _semesters = p,
        ready: _major != null,
        error: _error('teaching_scope.semester_ids'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final campus = widget.campus?.name ?? widget.data?.campus ?? '';
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: _adding ? 'Add staff member' : 'Save changes',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: _adding ? 'Add staff' : 'Edit staff',
              subtitle: campus,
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
                    _section('Role', Icons.badge_rounded, [
                      AdmSelect(
                        label: 'Role',
                        value: _role?.text,
                        errorText: _error('role_id') ?? _error('role'),
                        onTap: _loadingSchema ? null : _chooseRole,
                      ),
                      if (_loadingSchema)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: LinearProgressIndicator(),
                        ),
                    ]),
                    if (_role != null) ...[
                      _section('Account', Icons.person_rounded, [
                        _input(
                          'name',
                          'Full name',
                          _name,
                          capitalization: TextCapitalization.words,
                        ),
                        _input(
                          'email',
                          'Email',
                          _email,
                          keyboard: TextInputType.emailAddress,
                        ),
                        _input(
                          'phone',
                          'Mobile (10 digits)',
                          _phone,
                          digits: 10,
                        ),
                        _input(
                          'password',
                          _adding ? 'Password' : 'New password (optional)',
                          _password,
                          obscure: true,
                          helper: _adding
                              ? null
                              : 'Leave empty to keep the current password.',
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Active account',
                            style: AdmText.strong(),
                          ),
                          subtitle: Text(
                            'Turn off to stop this person signing in.',
                            style: AdmText.small(),
                          ),
                          value: _active,
                          onChanged: (v) => _change(() => _active = v),
                        ),
                        const SizedBox(height: 8),
                      ]),
                      if (_schema.fields.isNotEmpty)
                        _section('Role details', Icons.tune_rounded, [
                          for (final f in _schema.fields) _roleField(f),
                        ]),
                      if (_schema.teaching != null)
                        _section(
                          _schema.teaching == 'school'
                              ? 'Teaching classes'
                              : 'Teaching semesters',
                          Icons.class_rounded,
                          _teaching(),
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

/// Pick several values from a list (classes, semesters).
/// A list with a tick on each row; "Done" returns the ticked ones.
class MultiPickSheet extends StatefulWidget {
  const MultiPickSheet({
    super.key,
    required this.title,
    required this.current,
    required this.load,
  });
  final String title;
  final List<Pick> current;
  final Future<List<Opt>> Function(String q) load;

  @override
  State<MultiPickSheet> createState() => MultiPickSheetState();
}

class MultiPickSheetState extends State<MultiPickSheet> {
  late final _chosen = {for (final p in widget.current) p.id: p.text};
  List<Opt>? _items;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget
        .load('')
        .then(
          (v) {
            if (mounted) setState(() => _items = v);
          },
          onError: (Object e) {
            if (mounted) setState(() => _error = e);
          },
        );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .75,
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
                  onPressed: () => Navigator.pop(context, [
                    for (final e in _chosen.entries) (id: e.key, text: e.value),
                  ]),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
          Flexible(
            child: _error != null
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Could not load this list.'),
                  )
                : _items == null
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final o in _items!)
                        CheckboxListTile(
                          title: Text(o.text),
                          value: _chosen.containsKey(o.id),
                          onChanged: (on) => setState(() {
                            if (on ?? false) {
                              _chosen[o.id] = o.text;
                            } else {
                              _chosen.remove(o.id);
                            }
                          }),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
}
