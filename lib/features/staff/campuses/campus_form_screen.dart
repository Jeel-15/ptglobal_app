import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/feedback.dart';
import '../../../core/network/api_exception.dart';
import '../../profile/picker_sheet.dart';
import '../../profile/profile_repository.dart';
import '../ui/admin_theme.dart';
import '../ui/admin_widgets.dart';
import 'campuses_data.dart';

/// The website's Edit school or college window: the contact person who
/// owns the login, the campus itself, and where it is.
class CampusFormScreen extends ConsumerWidget {
  const CampusFormScreen({super.key, required this.kind, required this.id});
  final CampusKind kind;
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(campusFormProvider((kind, id)));
    return async.when(
      data: (d) => _Form(kind: kind, id: id, data: d),
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Edit')),
        body: const Padding(padding: EdgeInsets.all(16), child: AdmLoading()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Edit')),
        body: Center(
          child: TextButton(
            onPressed: () => ref.invalidate(campusFormProvider((kind, id))),
            child: const Text('Could not load. Tap to retry.'),
          ),
        ),
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.kind, required this.id, required this.data});
  final CampusKind kind;
  final int id;
  final CampusFormData data;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final bool _school = widget.kind == 'school';

  late final List<String> _texts = [
    'contact_name',
    'contact_phone',
    'contact_email',
    'designation',
    'name',
    _school ? 'udise_code' : 'aishe_code',
    if (!_school) 'institution_type',
    'address',
    'pincode',
    'password',
    'password_confirmation',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _texts) f: TextEditingController(text: widget.data.text(f)),
  };

  /// The one list value each picker holds; "other" is typed by hand.
  late final Map<String, Opt?> _sel = {
    for (final k in [
      _school ? 'board' : 'university',
      'country',
      'state',
      'city',
    ])
      k: _saved(k),
  };
  late bool _active = widget.data.number('status') != 0;

  Map<String, List<String>> _errors = {};
  String? _note;
  bool _busy = false;
  bool _dirty = false;

  bool get _needPassword => !widget.data.hasOwner;
  String get _noun => _school ? 'school' : 'college';
  String get _main => _school ? 'board' : 'university';

  Opt? _saved(String key) {
    final v = widget.data.choice(key);
    return v == null ? null : Opt(v.$1, v.$2);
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
    // What the last save said is old once something is changed.
    _note = null;
    f();
  });

  void _set(String key, Opt o) => _change(() {
    if (_sel[key]?.id != o.id) {
      if (key == 'country') {
        _sel['state'] = null;
        _sel['city'] = null;
      }
      if (key == 'state') _sel['city'] = null;
    }
    _sel[key] = o;
    _errors.remove('${key}_id');
    _errors.remove('${key}_other_name');
  });

  String? _error(String field) => _errors[field]?.first;

  Future<List<Opt>> _masters(
    String path,
    Map<String, dynamic> query,
    String q,
  ) async {
    final list = await ref.read(profileRepoProvider).options(path, {
      ...query,
      if (q.isNotEmpty) 'q': q,
    });
    // Some lists come whole: the server does not search them itself.
    final here = const {'boards', 'countries', 'states'}.contains(path);
    final typed = q.toLowerCase();
    return [
      for (final o in list)
        if (!here || o.text.toLowerCase().contains(typed))
          Opt(o.id, o.text.split(' — ').first.split(' · ').first),
    ];
  }

  Future<void> _pick(
    String key,
    String title,
    String path,
    Map<String, dynamic> query, {
    bool other = false,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: title,
        search: true,
        allowOther: other,
        selectedId: _sel[key]?.id,
        load: (q) => _masters(path, query, q),
      ),
    );
    if (o != null && mounted) _set(key, o);
  }

  Widget _list(
    String key,
    String label,
    String path,
    Map<String, dynamic> query, {
    bool ready = true,
    bool other = false,
  }) => AdmSelect(
    label: label,
    value: _sel[key]?.text,
    errorText: _error('${key}_id') ?? _error('${key}_other_name'),
    onTap: ready ? () => _pick(key, label, path, query, other: other) : null,
  );

  /// `<key>_id`, or `<key>_other_name` for something typed by hand.
  Map<String, dynamic> _value(String key) {
    final o = _sel[key];
    return o != null && o.id == PickerSheet.otherId
        ? {'${key}_id': null, '${key}_other_name': o.text}
        : {'${key}_id': o?.id};
  }

  Map<String, dynamic> get _body {
    String t(String f) => _c[f]!.text.trim();
    return {
      'contact_name': t('contact_name'),
      'contact_phone': t('contact_phone'),
      'contact_email': t('contact_email'),
      'designation': t('designation'),
      'name': t('name'),
      if (_school)
        'udise_code': t('udise_code')
      else ...{
        'aishe_code': t('aishe_code'),
        'institution_type': t('institution_type'),
      },
      ..._value(_main),
      ..._value('country'),
      ..._value('state'),
      ..._value('city'),
      'address': t('address'),
      'pincode': t('pincode'),
      'status': _active ? 1 : 0,
      if (_c['password']!.text.isNotEmpty || _needPassword) ...{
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
          .read(campusesRepoProvider)
          .save(widget.kind, widget.id, _body);
      if (!mounted) return;
      ref.invalidate(campusFormProvider((widget.kind, widget.id)));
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
    TextCapitalization capitalization = TextCapitalization.none,
  }) => AdmInput(
    label: label,
    controller: _c[field]!,
    keyboard: keyboard,
    digits: digits,
    obscure: obscure,
    lines: lines,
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
    bool real(String k) => (_sel[k]?.id ?? 0) > 0;
    int? id(String k) => _sel[k]?.id;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        bottomNavigationBar: AdmBottomBar(
          note: _note,
          child: AdmButton(
            label: 'Save changes',
            busy: _busy,
            onPressed: _save,
          ),
        ),
        body: Column(
          children: [
            AdmHero(
              title: 'Edit $_noun',
              subtitle: widget.data.text('name'),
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
                    _section('Contact person', Icons.person_rounded, [
                      _input(
                        'contact_name',
                        'Full name',
                        capitalization: TextCapitalization.words,
                      ),
                      _input(
                        'contact_email',
                        'Email (login)',
                        keyboard: TextInputType.emailAddress,
                      ),
                      _input('contact_phone', 'Mobile (10 digits)', digits: 10),
                      _input(
                        'designation',
                        'Designation',
                        capitalization: TextCapitalization.words,
                      ),
                      _input(
                        'password',
                        _needPassword ? 'Password' : 'New password (optional)',
                        obscure: true,
                      ),
                      _input(
                        'password_confirmation',
                        'Confirm password',
                        obscure: true,
                      ),
                    ]),
                    _section(
                      _school ? 'School' : 'College',
                      _school
                          ? Icons.school_rounded
                          : Icons.account_balance_rounded,
                      [
                        _input(
                          'name',
                          _school ? 'School name' : 'College name',
                          capitalization: TextCapitalization.words,
                        ),
                        _input(
                          _school ? 'udise_code' : 'aishe_code',
                          _school ? 'UDISE code' : 'AISHE code',
                        ),
                        if (_school)
                          _list(
                            'board',
                            'Board',
                            'boards',
                            const {},
                            other: true,
                          )
                        else ...[
                          _list(
                            'university',
                            'University',
                            'universities',
                            const {},
                            other: true,
                          ),
                          _input('institution_type', 'Institution type'),
                        ],
                      ],
                    ),
                    _section('Address', Icons.place_rounded, [
                      _list('country', 'Country', 'countries', const {}),
                      _list('state', 'State', 'states', {
                        'country_id': id('country'),
                      }, ready: real('country')),
                      _list('city', 'City', 'cities', {
                        'state_id': id('state'),
                      }, ready: real('state')),
                      _input(
                        'address',
                        'Address',
                        lines: 2,
                        capitalization: TextCapitalization.sentences,
                      ),
                      _input('pincode', 'Pincode (6 digits)', digits: 6),
                    ]),
                    _section('Other', Icons.tune_rounded, [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Active', style: AdmText.body()),
                        subtitle: Text(
                          'An inactive $_noun cannot be used.',
                          style: AdmText.small(),
                        ),
                        value: _active,
                        onChanged: (v) => _change(() => _active = v),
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
