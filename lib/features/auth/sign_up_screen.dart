import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/field.dart';
import 'data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../profile/account_screen.dart' show PasswordField;
import '../profile/picker_sheet.dart';
import '../profile/profile_repository.dart';
import '../../core/session/auth_models.dart';
import 'google_button.dart';
import 'otp_screen.dart';

/// Student sign-up, the same fields and rules as the website form.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key, this.school = false, this.social});

  /// Preselected track (from the welcome screen).
  final bool school;
  final SocialDraft? social;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpState();
}

/// One campus dropdown.
class _Pick {
  const _Pick(
    this.key,
    this.label,
    this.path, {
    this.needs = const [],
    this.query = const {},
    this.search = false,
    this.other = false,
  });
  final String key;
  final String label;
  final String path;

  /// Fields that must be chosen first.
  final List<String> needs;

  /// Query parameter -> field whose chosen id filters the list.
  final Map<String, String> query;
  final bool search;

  /// The website lets the student type it when it is not listed.
  final bool other;
}

const _place = [
  _Pick('country', 'Country', 'countries', other: true),
  _Pick(
    'state',
    'State',
    'states',
    needs: ['country'],
    query: {'country_id': 'country'},
    search: true,
    other: true,
  ),
  _Pick(
    'city',
    'City',
    'cities',
    needs: ['state'],
    query: {'state_id': 'state'},
    search: true,
    other: true,
  ),
];

const _schoolPicks = [
  _Pick(
    'board',
    'Board',
    'boards',
    needs: ['country'],
    query: {'country_id': 'country'},
    search: true,
    other: true,
  ),
  _Pick(
    'school',
    'School',
    'schools',
    needs: ['board'],
    query: {'board_id': 'board'},
    search: true,
    other: true,
  ),
  _Pick(
    'medium',
    'Medium',
    'mediums',
    needs: ['board'],
    query: {'board_id': 'board'},
  ),
  _Pick(
    'grade',
    'Class / Grade',
    'grades',
    needs: ['board'],
    query: {'board_id': 'board', 'medium_id': 'medium'},
  ),
];

const _collegePicks = [
  _Pick(
    'university',
    'University',
    'universities',
    needs: ['country'],
    query: {'country_id': 'country'},
    search: true,
    other: true,
  ),
  _Pick(
    'college',
    'College',
    'colleges',
    needs: ['university'],
    query: {'university_id': 'university'},
    search: true,
    other: true,
  ),
  _Pick(
    'degree_level',
    'Degree level',
    'degree-levels',
    needs: ['college'],
    query: {'college_id': 'college'},
  ),
  _Pick(
    'degree',
    'Degree',
    'degrees',
    needs: ['degree_level'],
    query: {'degree_level_id': 'degree_level', 'college_id': 'college'},
    search: true,
    other: true,
  ),
  _Pick(
    'major',
    'Major',
    'majors',
    needs: ['degree'],
    query: {'degree_id': 'degree'},
    search: true,
    other: true,
  ),
  _Pick(
    'semester',
    'Semester',
    'semesters',
    needs: ['major'],
    query: {'major_id': 'major', 'degree_id': 'degree'},
  ),
];

class _SignUpState extends ConsumerState<SignUpScreen> {
  /// Set when the student arrived from, or chose, Google here.
  late SocialDraft? _social = widget.social;
  late final _name = TextEditingController(text: widget.social?.name ?? '');
  late final _email = TextEditingController(text: widget.social?.email ?? '');
  final _mobile = TextEditingController();
  final _whatsapp = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  late bool _school = widget.school;
  final _sel = <String, Opt>{};
  bool _sameWhatsapp = true;
  bool _terms = false;
  bool _busy = false;
  String? _err;
  Map<String, String> _fieldErr = {};

  List<_Pick> get _picks => [
    ..._place,
    ...(_school ? _schoolPicks : _collegePicks),
  ];

  @override
  void dispose() {
    for (final c in [_name, _email, _mobile, _whatsapp, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A new parent choice clears everything that was filtered by it.
  void _choose(String key, Opt value) {
    setState(() {
      if (_sel[key]?.id != value.id || _sel[key]?.text != value.text) {
        final stale = {key};
        for (final p in [..._place, ..._schoolPicks, ..._collegePicks]) {
          if (p.needs.any(stale.contains) ||
              p.query.values.any(stale.contains)) {
            stale.add(p.key);
          }
        }
        stale.remove(key);
        stale.forEach(_sel.remove);
      }
      _sel[key] = value;
      _fieldErr.remove('${key}_id');
    });
  }

  /// The id of a listed choice; null when nothing was picked or it was typed.
  int? _listed(String key) {
    final id = _sel[key]?.id;
    return id == null || id == PickerSheet.otherId ? null : id;
  }

  bool _typed(String key) => _sel[key]?.id == PickerSheet.otherId;

  /// Filters for a list. When a parent was typed ("not in the list") the
  /// website asks for its common list instead; without that the next
  /// dropdown would be empty and sign-up would be stuck.
  Map<String, dynamic> _query(_Pick p) {
    final common = <String, dynamic>{
      'common': 1,
      'country_id': ?_listed('country'),
    };
    final campusTyped = _typed('university') || _typed('college');
    switch (p.key) {
      case 'medium' when _typed('board'):
        return common;
      case 'grade' when _typed('board'):
        return {...common, 'medium_id': ?_listed('medium')};
      case 'degree_level':
        final college = _listed('college');
        if (college != null) return {'college_id': college};
        final university = _listed('university');
        if (university != null) return {'university_id': university};
        return common;
      case 'degree':
        return {
          'degree_level_id': ?_listed('degree_level'),
          if (campusTyped) 'common': 1 else 'college_id': ?_listed('college'),
        };
      case 'semester':
        final major = _listed('major');
        final degree = _listed('degree');
        if (major != null) return {'major_id': major};
        if (degree != null) return {'degree_id': degree};
        return {'common': 1};
    }
    return {for (final e in p.query.entries) e.key: ?_listed(e.value)};
  }

  Future<void> _open(_Pick p) async {
    FocusScope.of(context).unfocus();
    final repo = ref.read(profileRepoProvider);
    final query = _query(p);
    final chosen = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PickerSheet(
        title: p.label,
        search: p.search,
        allowOther: p.other,
        selectedId: _sel[p.key]?.id,
        load: (q) => repo.options(p.path, {...query, if (q.isNotEmpty) 'q': q}),
      ),
    );
    if (chosen != null) _choose(p.key, chosen);
  }

  /// What can be checked before asking the server.
  Map<String, String> _check() {
    final digits = RegExp(r'^\d{10}$');
    final out = <String, String>{};
    if (_name.text.trim().isEmpty) out['name'] = 'Enter your name.';
    if (!_email.text.trim().contains('@')) out['email'] = 'Enter your email.';
    if (!digits.hasMatch(_mobile.text)) {
      out['mobile'] = 'Enter a 10-digit mobile number.';
    }
    if (!_sameWhatsapp && !digits.hasMatch(_whatsapp.text)) {
      out['whatsapp'] = 'Enter a 10-digit WhatsApp number.';
    }
    if (_social == null) {
      if (_pw.text.length < 8) out['password'] = 'At least 8 characters.';
      if (_pw.text != _pw2.text) out['password2'] = 'Passwords do not match.';
    }
    for (final p in _picks) {
      if (_sel[p.key] == null) out['${p.key}_id'] = 'Required';
    }
    if (!_terms) out['terms'] = 'Please accept the terms.';
    return out;
  }

  Map<String, dynamic> _body() {
    final social = _social;
    return {
      'name': _name.text.trim(),
      'email': _email.text.trim().toLowerCase(),
      'mobile': _mobile.text,
      'whatsapp': _sameWhatsapp ? _mobile.text : _whatsapp.text,
      'student_track': _school ? 'school' : 'college',
      'terms': true,
      if (social == null) ...{
        'password': _pw.text,
        'password_confirmation': _pw2.text,
      } else ...{
        'social_provider': social.provider,
        'social_token': social.token,
      },
      for (final p in _picks)
        if (_sel[p.key]!.id == PickerSheet.otherId)
          '${p.key}_other_name': _sel[p.key]!.text
        else
          '${p.key}_id': _sel[p.key]!.id,
    };
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final local = _check();
    if (local.isNotEmpty) {
      Haptics.error();
      setState(() {
        _fieldErr = local;
        _err = 'Please fill the highlighted fields.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
      _fieldErr = {};
    });
    try {
      final body = _body();
      var session = await ref.read(authRepoProvider).register(body);
      if (!mounted) return;
      if (session == null) {
        final email = body['email'] as String;
        session = await Navigator.of(context).push<AuthResult>(
          FadeUpRoute(
            builder: (_) =>
                OtpScreen(login: email, email: email, password: _pw.text),
          ),
        );
        if (!mounted) return;
        if (session == null) {
          // Left the code screen: signing in later will ask for it again.
          Navigator.of(context).pop();
          return;
        }
      }
      Haptics.success();
      final navigator = Navigator.of(context);
      await ref.read(sessionProvider.notifier).signIn(session);
      navigator.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      setState(() {
        _busy = false;
        _fieldErr = {
          for (final f in e.errors.entries)
            if (f.value.isNotEmpty)
              f.key.replaceAll('_other_name', '_id'): f.value.first,
        };
        _err = e.kind == ApiErrorKind.validation
            ? (e.errors.values.firstOrNull?.firstOrNull ?? e.message)
            : e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      title: Text('Create account', style: PtgText.display(22, weight: 700)),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_rounded, color: Ptg.navy),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ),
    // Not a lazy list: every field keeps its state and can be scrolled to.
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_social != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                'Almost done: your email came from your account. Add your '
                'mobile and campus details.',
                style: PtgText.body(14, color: Ptg.muted, weight: 700),
              ),
            ),
          if (_social == null) ...[
            GoogleButton(
              enabled: !_busy,
              onSession: (session) async {
                // This Google account already exists: just sign in.
                final navigator = Navigator.of(context);
                await ref.read(sessionProvider.notifier).signIn(session);
                navigator.popUntil((r) => r.isFirst);
              },
              onNewStudent: (draft) async => setState(() {
                _social = draft;
                if (draft.name.isNotEmpty) _name.text = draft.name;
                _email.text = draft.email;
                _fieldErr = {};
                _err = null;
              }),
            ),
            const SizedBox(height: 14),
          ],
          Wrap(
            spacing: 8,
            children: [
              for (final (school, label) in const [
                (true, 'School student'),
                (false, 'College student'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _school == school,
                  onSelected: (_) => setState(() => _school = school),
                  selectedColor: Ptg.tintTeal,
                  labelStyle: PtgText.body(14, weight: 800),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _input(
            'Full name',
            _name,
            'name',
            caps: TextCapitalization.words,
            autofill: const [AutofillHints.name],
          ),
          _input(
            'Email',
            _email,
            'email',
            keyboard: TextInputType.emailAddress,
            enabled: _social == null,
            autofill: const [AutofillHints.email],
          ),
          _input(
            'Mobile number',
            _mobile,
            'mobile',
            digits: true,
            autofill: const [AutofillHints.telephoneNumberNational],
          ),
          CheckboxListTile(
            value: _sameWhatsapp,
            onChanged: (v) => setState(() => _sameWhatsapp = v ?? true),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'WhatsApp is the same number',
              style: PtgText.body(14, weight: 700),
            ),
          ),
          if (!_sameWhatsapp)
            _input('WhatsApp number', _whatsapp, 'whatsapp', digits: true),
          if (_social == null) ...[
            PasswordField(
              controller: _pw,
              label: 'Password',
              newPassword: true,
            ),
            _error('password'),
            PasswordField(
              controller: _pw2,
              label: 'Password again',
              newPassword: true,
              last: true,
            ),
            _error('password2'),
          ],
          const SizedBox(height: 6),
          Text('Campus', style: PtgText.display(20, weight: 700)),
          const SizedBox(height: 10),
          for (final p in _picks) _picker(p),
          CheckboxListTile(
            value: _terms,
            onChanged: (v) => setState(() => _terms = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'I accept the Terms and Privacy Policy',
              style: PtgText.body(14, weight: 700),
            ),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final (label, path) in const [
                ('Read terms', '/terms'),
                ('Read privacy policy', '/privacy'),
              ])
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse(Env.webUrl(path)),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    label,
                    style: PtgText.body(13, weight: 800, color: Ptg.tealDark),
                  ),
                ),
            ],
          ),
          _error('terms'),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _err!,
                style: PtgText.body(14, color: Ptg.danger, weight: 800),
              ),
            ),
          ChunkyButton(
            label: 'Create account',
            loading: _busy,
            onPressed: _submit,
          ),
        ],
      ),
    ),
  );

  Widget _error(String key) => _fieldErr[key] == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            _fieldErr[key]!,
            style: PtgText.body(12.5, color: Ptg.danger, weight: 800),
          ),
        );

  Widget _input(
    String label,
    TextEditingController c,
    String key, {
    TextInputType? keyboard,
    bool digits = false,
    bool enabled = true,
    TextCapitalization caps = TextCapitalization.none,
    Iterable<String>? autofill,
  }) => PtgField(
    label: label,
    controller: c,
    errorText: _fieldErr[key],
    keyboard: digits ? TextInputType.number : keyboard,
    digits: digits ? 10 : null,
    enabled: enabled,
    capitalization: caps,
    autofill: autofill,
  );

  Widget _picker(_Pick p) {
    final ready = p.needs.every(_sel.containsKey);
    final value = _sel[p.key]?.text;
    final err = _fieldErr['${p.key}_id'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p.label, style: PtgText.body(13, color: Ptg.muted, weight: 800)),
          const SizedBox(height: 5),
          Pressable(
            onTap: ready ? () => _open(p) : null,
            scale: .98,
            child: Container(
              key: ValueKey('pick_${p.key}'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              decoration: BoxDecoration(
                color: ready ? Colors.white : Ptg.tintNavy,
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
                      value ??
                          (ready ? 'Select' : 'Select the field above first'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PtgText.body(
                        15,
                        weight: 700,
                        color: value == null ? Ptg.muted : Ptg.navy,
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, color: Ptg.muted),
                ],
              ),
            ),
          ),
          _error('${p.key}_id'),
        ],
      ),
    );
  }
}
