import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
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

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  bool get _changed =>
      _name.text.trim() != widget.profile.user.name.trim() ||
      _phone.text.trim() != (widget.profile.user.phone ?? '').trim();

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
      final p = await ref
          .read(staffRepoProvider)
          .update(
            name: _name.text.trim(),
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          );
      await ref.read(sessionProvider.notifier).updateUser(p.user);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _err = {
          for (final k in const ['name', 'phone'])
            if (e.firstError(k) != null) k: e.firstError(k)!,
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
        ],
      ),
    ),
  );
}
