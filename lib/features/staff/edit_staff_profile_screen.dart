import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback.dart';
import '../../core/util/class_label.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../profile/picker_sheet.dart';
import '../profile/profile_repository.dart';
import 'staff/staff_form_screen.dart' show MultiPickSheet;
import 'staff_data.dart';
import 'ui/admin_theme.dart';
import 'ui/admin_widgets.dart';

/// Name and phone. The email stays as it is here: changing it asks the person
/// to verify the new address again, which the website does.
class EditStaffProfileScreen extends ConsumerStatefulWidget {
  const EditStaffProfileScreen({super.key, required this.profile});
  final StaffProfile profile;

  @override
  ConsumerState<EditStaffProfileScreen> createState() => _EditState();
}

class _EditState extends ConsumerState<EditStaffProfileScreen> {
  late final _name = TextEditingController(text: widget.profile.user.name);
  late final _phone = TextEditingController(
    text: widget.profile.user.phone ?? '',
  );
  late final _email = TextEditingController(text: widget.profile.user.email);
  bool _busy = false;
  Map<String, String> _err = {};
  String? _note;

  // Teaching classes / semesters, only for a role that teaches.
  late final TeachingScope? _scope = widget.profile.teaching;
  late Opt? _first = _scope?.college == true
      ? (_scope?.majorId == null
            ? null
            : Opt(_scope!.majorId!, _scope.majorName ?? 'Major'))
      : (_scope?.mediumId == null
            ? null
            : Opt(_scope!.mediumId!, _scope.mediumName ?? 'Medium'));
  late List<({int id, String text})> _many = [...?_scope?.picked];
  bool _teachDirty = false;

  bool get _teaches => _scope?.canEdit ?? false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  bool get _detailsChanged =>
      _name.text.trim() != widget.profile.user.name.trim() ||
      _phone.text.trim() != (widget.profile.user.phone ?? '').trim();

  bool get _changed => _detailsChanged || _teachDirty;

  Future<List<Opt>> _masters(String path, String q) async {
    final list = await ref.read(profileRepoProvider).options(path, {
      // The public lists need the board (school) or degree (college) the
      // person already works under.
      if (path == 'mediums' || path == 'grades') 'board_id': _scope?.boardId,
      if (path == 'grades') 'medium_id': _first?.id,
      if (path == 'majors') 'degree_id': _scope?.degreeId,
      if (path == 'semesters') 'major_id': _first?.id,
      if (q.isNotEmpty) 'q': q,
    });
    return [
      for (final o in list)
        Opt(
          o.id,
          path == 'grades'
              ? classLabel(o.text)
              : o.text.split(' — ').first.split(' · ').first,
        ),
    ];
  }

  Future<void> _pickFirst() async {
    final college = _scope?.college == true;
    // A college list of majors needs the degree the person already works
    // under; without one the list would only say "No results".
    if (college && _scope?.degreeId == null) {
      showToast(
        context,
        'Your degree is not set yet. Ask your campus admin to set it, then come back here.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final o = await showModalBottomSheet<Opt>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PickerSheet(
        title: college ? 'Major' : 'Medium',
        search: true,
        selectedId: _first?.id,
        load: (q) => _masters(college ? 'majors' : 'mediums', q),
      ),
    );
    if (o == null || !mounted) return;
    setState(() {
      if (_first?.id != o.id) _many = [];
      _first = o;
      _teachDirty = true;
      _err = {..._err}..remove('first');
    });
  }

  Future<void> _pickMany() async {
    final college = _scope?.college == true;
    FocusManager.instance.primaryFocus?.unfocus();
    final p = await showModalBottomSheet<List<({int id, String text})>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MultiPickSheet(
        title: college ? 'Semesters taught' : 'Classes taught',
        current: _many,
        load: (q) => _masters(college ? 'semesters' : 'grades', q),
      ),
    );
    if (p == null || !mounted) return;
    setState(() {
      _many = p;
      _teachDirty = true;
      _err = {..._err}..remove('many');
    });
  }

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
            style: TextButton.styleFrom(foregroundColor: Adm.bad),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) navigator.pop(false);
  }

  Future<void> _save() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (_name.text.trim().isEmpty) {
      setState(() => _err = {'name': 'Enter your name.'});
      return;
    }
    setState(() {
      _busy = true;
      _err = {};
      _note = null;
    });
    try {
      var p = widget.profile;
      if (_detailsChanged) {
        p = await ref
            .read(staffRepoProvider)
            .update(
              name: _name.text.trim(),
              phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            );
        await ref.read(sessionProvider.notifier).updateUser(p.user);
      }
      if (_teachDirty) {
        await ref
            .read(staffRepoProvider)
            .saveTeaching(
              mediumId: _first?.id,
              majorId: _first?.id,
              ids: [for (final m in _many) m.id],
              college: _scope?.college == true,
            );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final college = _scope?.college == true;
      setState(() {
        _err = {
          for (final k in const ['name', 'phone'])
            if (e.firstError(k) != null) k: e.firstError(k)!,
          if (e.firstError(college ? 'major_id' : 'medium_id') != null)
            'first': e.firstError(college ? 'major_id' : 'medium_id')!,
          if (e.firstError(college ? 'semester_ids' : 'grade_ids') != null)
            'many': e.firstError(college ? 'semester_ids' : 'grade_ids')!,
        };
        _note = _err.isEmpty ? e.friendly : null;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_name, _phone]),
    builder: (context, child) => PopScope(
      canPop: !_changed || _busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: child!,
    ),
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).maybePop(false),
        ),
        title: const Text('Edit profile'),
      ),
      bottomNavigationBar: AdmBottomBar(
        note: _note,
        child: AdmButton(label: 'Save', busy: _busy, onPressed: _save),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          AdmPanel(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            children: [
              AdmInput(
                label: 'Full name',
                controller: _name,
                errorText: _err['name'],
                capitalization: TextCapitalization.words,
                autofill: const [AutofillHints.name],
              ),
              AdmInput(
                label: 'Phone',
                controller: _phone,
                errorText: _err['phone'],
                digits: 10,
                action: TextInputAction.done,
                onSubmitted: (_) => _save(),
                autofill: const [AutofillHints.telephoneNumberNational],
              ),
              AdmInput(
                label: 'Email',
                controller: _email,
                enabled: false,
                helper:
                    'To change your email, use the website: the new address has '
                    'to be verified again.',
              ),
            ],
          ),
          if (_teaches) ...[
            AdmHeading(
              _scope!.college ? 'Teaching semesters' : 'Teaching classes',
            ),
            AdmPanel(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              children: [
                AdmSelect(
                  label: _scope.college ? 'Major / branch' : 'Medium',
                  value: _first?.text,
                  errorText: _err['first'],
                  onTap: _pickFirst,
                ),
                AdmSelect(
                  label: _scope.college
                      ? (_scope.required
                            ? 'Semesters taught'
                            : 'Semesters taught (optional)')
                      : (_scope.required
                            ? 'Classes taught'
                            : 'Classes taught (optional)'),
                  value: _many.isEmpty
                      ? null
                      : _many.map((m) => m.text).join(', '),
                  errorText: _err['many'],
                  onTap: _first == null ? null : _pickMany,
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}
