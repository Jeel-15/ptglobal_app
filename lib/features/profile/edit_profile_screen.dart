import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/field.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import 'picker_sheet.dart';
import 'profile_repository.dart';

/// Edit profile (web: Profile tab "Edit"). Same fields and cascades as the
/// website; option lists come from the public `/masters/*` API.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, required this.data});
  final ProfileData data;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditState();
}

class _EditState extends ConsumerState<EditProfileScreen> {
  late final _name = TextEditingController(text: widget.data.user.name);
  late final _wa = TextEditingController(
    text: asStr(widget.data.student['whatsapp']) ?? '',
  );
  late final _addr = TextEditingController(
    text: asStr(widget.data.student['address']) ?? '',
  );
  late final _pin = TextEditingController(
    text: asStr(widget.data.student['pincode']) ?? '',
  );
  String? _gender;
  DateTime? _dob;

  /// key (country, state, ...) -> selected option.
  final Map<String, Opt?> _sel = {};
  bool _saving = false;
  String? _err;
  Map<String, List<String>> _fieldErr = {};

  bool get _school => widget.data.isSchool;

  late String _initial;

  /// Everything the person can change, as one string.
  String _sig() => [
    _name.text,
    _wa.text,
    _addr.text,
    _pin.text,
    _gender,
    _dob,
    for (final e in _sel.entries) '${e.key}:${e.value?.id}',
  ].join('|');

  bool get _dirty => !_saving && _sig() != _initial;

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('What you changed here has not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true) navigator.pop(false);
  }

  @override
  void initState() {
    super.initState();
    final s = widget.data.student;
    _gender = asStr(s['gender']);
    final d = asStr(s['date_of_birth']);
    if (d != null) _dob = DateTime.tryParse(d);
    void seed(String key, String obj) {
      final id = widget.data.id('${key}_id');
      final name = widget.data.name(obj);
      _sel[key] = (id != null && name != null) ? Opt(id, name) : null;
    }

    for (final k in [
      ('country', 'country'),
      ('state', 'state'),
      ('city', 'city'),
    ]) {
      seed(k.$1, k.$2);
    }
    if (_school) {
      for (final k in [
        ('school', 'school'),
        ('board', 'board'),
        ('grade', 'grade'),
        ('medium', 'medium'),
      ]) {
        seed(k.$1, k.$2);
      }
    } else {
      for (final k in [
        ('college', 'college'),
        ('degree_level', 'degree_level'),
        ('degree', 'degree'),
        ('major', 'major'),
        ('semester', 'semester'),
      ]) {
        seed(k.$1, k.$2);
      }
    }
    _initial = _sig();
    for (final c in [_name, _wa, _addr, _pin]) {
      c.addListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _wa.dispose();
    _addr.dispose();
    _pin.dispose();
    super.dispose();
  }

  int? _id(String k) => _sel[k]?.id;

  /// Clearing children when a parent changes keeps the data consistent.
  late final _children = <String, List<String>>{
    'country': ['state', 'city'],
    'state': ['city'],
    // On the website's profile form the medium does not depend on the board.
    'board': ['grade', if (widget.data.user.needsOnboarding) 'medium'],
    'degree_level': ['degree', 'major', 'semester'],
    'degree': ['major', 'semester'],
    'major': ['semester'],
  };

  void _set(String key, Opt o) {
    setState(() {
      if (_sel[key]?.id != o.id) {
        for (final c in _children[key] ?? const <String>[]) {
          _sel[c] = null;
        }
      }
      _sel[key] = o;
      _fieldErr.remove('${key}_id');
    });
  }

  Future<void> _pick(
    String key,
    String title,
    String path,
    Map<String, dynamic> query, {
    bool search = false,
    Map<String, dynamic>? fallback,
  }) async {
    final repo = ref.read(profileRepoProvider);
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PickerSheet(
        title: title,
        search: search,
        selectedId: _id(key),
        load: (q) async {
          final search = {if (q.isNotEmpty) 'q': q};
          var list = await repo.options(path, {...query, ...search});
          if (list.isEmpty && fallback != null) {
            list = await repo.options(path, {...fallback, ...search});
          }
          if (path != 'mediums') return list;
          // The all-boards list says "ENGLISH — <some board>"; keep the name.
          return [for (final o in list) Opt(o.id, o.text.split(' — ').first)];
        },
      ),
    );
    if (o != null) _set(key, o);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    // An unfinished profile must end up complete, or the app (like the
    // website) would keep asking.
    if (widget.data.user.needsOnboarding) {
      final missing = [
        'country',
        'state',
        'city',
        ...(_school
            ? ['school', 'board', 'grade', 'medium']
            : ['college', 'degree_level', 'degree', 'major', 'semester']),
      ].where((k) => _id(k) == null).toList();
      if (missing.isNotEmpty) {
        setState(() {
          _err = 'Please fill the highlighted fields.';
          _fieldErr = {
            for (final k in missing) '${k}_id': ['Required'],
          };
        });
        return;
      }
    }
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'whatsapp': _wa.text.trim().isEmpty ? null : _wa.text.trim(),
      'gender': _gender,
      'date_of_birth': _dob == null
          ? null
          : DateFormat('yyyy-MM-dd').format(_dob!),
      'address': _addr.text.trim().isEmpty ? null : _addr.text.trim(),
      'pincode': _pin.text.trim().isEmpty ? null : _pin.text.trim(),
      'country_id': _id('country'),
      'state_id': _id('state'),
      'city_id': _id('city'),
      if (_school) ...{
        'school_id': _id('school'),
        'board_id': _id('board'),
        'grade_id': _id('grade'),
        'medium_id': _id('medium'),
      } else ...{
        'college_id': _id('college'),
        'degree_level_id': _id('degree_level'),
        'degree_id': _id('degree'),
        'major_id': _id('major'),
        'semester_id': _id('semester'),
      },
    };
    setState(() {
      _saving = true;
      _err = null;
      _fieldErr = {};
    });
    try {
      final saved = await ref.read(profileRepoProvider).update(body);
      await ref.read(sessionProvider.notifier).updateUser(saved.user);
      if (!mounted) return;
      Haptics.success();
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      setState(() {
        _saving = false;
        _fieldErr = e.errors;
        _err = e.kind == ApiErrorKind.validation
            ? 'Please fix the highlighted fields.'
            : e.friendly;
      });
    }
  }

  String? _e(String f) => _fieldErr[f]?.first;

  @override
  Widget build(BuildContext context) {
    final cid = _id('country');
    final sid = _id('state');
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        backgroundColor: Ptg.cream,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Text('Edit profile', style: PtgText.display(22, weight: 700)),
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close_rounded, color: Ptg.navy),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        // Save stays in reach however long the form is.
        bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                10 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_err != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _err!,
                        textAlign: TextAlign.center,
                        style: PtgText.body(14, color: Ptg.danger, weight: 800),
                      ),
                    ),
                  ChunkyButton(
                    label: 'Save',
                    height: 52,
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            _Section('Account', [
              _text('Full name', _name, err: _e('name')),
              _text(
                'WhatsApp number',
                _wa,
                err: _e('whatsapp'),
                digits: 10,
                keyboard: TextInputType.number,
              ),
              Text(
                "Email and mobile can't be changed here.",
                style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
              ),
            ]),
            _Section('Campus', [
              _sel_('Country', 'country', 'countries', {}, 'country_id'),
              _sel_(
                'State',
                'state',
                'states',
                {'country_id': cid},
                'state_id',
                need: cid != null,
              ),
              _sel_(
                'City',
                'city',
                'cities',
                {'state_id': sid},
                'city_id',
                need: sid != null,
                search: true,
              ),
              if (_school) ...[
                _sel_(
                  'School',
                  'school',
                  'schools',
                  // Like the website: the profile form lists every school; only
                  // finishing sign-up narrows them to the board.
                  {
                    if (widget.data.user.needsOnboarding)
                      'board_id': _id('board'),
                  },
                  'school_id',
                  search: true,
                ),
                _sel_(
                  'Board',
                  'board',
                  'boards',
                  {'country_id': cid},
                  'board_id',
                  need: cid != null,
                ),
                _sel_(
                  'Class / Grade',
                  'grade',
                  'grades',
                  {
                    'board_id': _id('board'),
                    if (widget.data.user.needsOnboarding)
                      'medium_id': _id('medium'),
                  },
                  'grade_id',
                  need: _id('board') != null,
                  fallback: widget.data.user.needsOnboarding
                      ? {'board_id': ?_id('board')}
                      : null,
                ),
                _sel_(
                  'Medium',
                  'medium',
                  'mediums',
                  // Profile form: every medium. Finishing sign-up: the board's,
                  // or every medium when the board has none listed.
                  widget.data.user.needsOnboarding
                      ? {'board_id': _id('board')}
                      : {'common': 1},
                  'medium_id',
                  need:
                      !widget.data.user.needsOnboarding || _id('board') != null,
                  fallback: widget.data.user.needsOnboarding
                      ? {'common': 1, 'country_id': ?cid}
                      : null,
                ),
              ] else ...[
                _sel_(
                  'College',
                  'college',
                  'colleges',
                  {},
                  'college_id',
                  search: true,
                ),
                _sel_(
                  'Degree level',
                  'degree_level',
                  'degree-levels',
                  {'college_id': _id('college')},
                  'degree_level_id',
                  need: _id('college') != null,
                  // A college with no programmes listed gets the common list.
                  fallback: {'common': 1, 'country_id': ?cid},
                ),
                _sel_(
                  'Degree',
                  'degree',
                  'degrees',
                  {
                    'degree_level_id': _id('degree_level'),
                    'college_id': _id('college'),
                    'include_id': widget.data.id('degree_id'),
                  },
                  'degree_id',
                  need: _id('degree_level') != null,
                ),
                _sel_(
                  'Major',
                  'major',
                  'majors',
                  {
                    'degree_id': _id('degree'),
                    'include_id': widget.data.id('major_id'),
                  },
                  'major_id',
                  need: _id('degree') != null,
                ),
                _sel_(
                  'Semester',
                  'semester',
                  'semesters',
                  {'major_id': _id('major'), 'degree_id': _id('degree')},
                  'semester_id',
                  need: _id('major') != null,
                ),
              ],
            ]),
            _Section('Personal', [
              Text(
                'Gender',
                style: PtgText.body(13, color: Ptg.muted, weight: 800),
              ),
              const SizedBox(height: 6),
              Wrap(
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
                      onSelected: (v) =>
                          setState(() => _gender = v ? g.$1 : null),
                      selectedColor: Ptg.tintTeal,
                      labelStyle: PtgText.body(14, weight: 800),
                      side: BorderSide(
                        color: _gender == g.$1 ? Ptg.teal : Ptg.line,
                        width: 1.5,
                      ),
                    ),
                  ChoiceChip(
                    label: const Text('Prefer not to say'),
                    selected: _gender == null,
                    onSelected: (_) => setState(() => _gender = null),
                    selectedColor: Ptg.tintTeal,
                    labelStyle: PtgText.body(14, weight: 800),
                    side: BorderSide(
                      color: _gender == null ? Ptg.teal : Ptg.line,
                      width: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _box(
                'Date of birth',
                _dob == null
                    ? 'Select date'
                    : DateFormat('d MMM y').format(_dob!),
                onTap: () async {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _dob ?? DateTime(now.year - 18),
                    firstDate: DateTime(1950),
                    lastDate: now.subtract(const Duration(days: 1)),
                  );
                  if (d != null) setState(() => _dob = d);
                },
                err: _e('date_of_birth'),
                placeholder: _dob == null,
              ),
              _text('Address', _addr, err: _e('address')),
              _text(
                'Pincode',
                _pin,
                err: _e('pincode'),
                digits: 6,
                keyboard: TextInputType.number,
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _sel_(
    String label,
    String key,
    String path,
    Map<String, dynamic> q,
    String errKey, {
    bool need = true,
    bool search = false,
    Map<String, dynamic>? fallback,
  }) {
    final query = {
      for (final e in q.entries)
        if (e.value != null) e.key: e.value,
    };
    return _box(
      label,
      _sel[key]?.text ?? (need ? 'Select' : 'Select the field above first'),
      placeholder: _sel[key] == null,
      err: _e(errKey),
      onTap: need
          ? () => _pick(
              key,
              label,
              path,
              query,
              search: search,
              fallback: fallback,
            )
          : null,
    );
  }

  Widget _box(
    String label,
    String value, {
    VoidCallback? onTap,
    String? err,
    bool placeholder = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PtgText.body(13, color: Ptg.muted, weight: 800)),
        const SizedBox(height: 6),
        Pressable(
          onTap: onTap,
          scale: .98,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            decoration: BoxDecoration(
              color: onTap == null ? Ptg.tintNavy : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: err != null ? Ptg.danger : Ptg.line,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(
                      15.5,
                      weight: 700,
                      color: placeholder ? Ptg.muted : Ptg.navy,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: Ptg.muted),
              ],
            ),
          ),
        ),
        if (err != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              err,
              style: PtgText.body(12.5, color: Ptg.danger, weight: 800),
            ),
          ),
      ],
    ),
  );

  Widget _text(
    String label,
    TextEditingController c, {
    String? err,
    int? digits,
    TextInputType? keyboard,
  }) => PtgField(
    label: label,
    controller: c,
    labelAbove: true,
    errorText: err,
    digits: digits,
    keyboard: keyboard,
    bottom: 14,
  );
}

/// A titled card holding one group of fields.
class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: PtgText.display(19, weight: 700)),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}
