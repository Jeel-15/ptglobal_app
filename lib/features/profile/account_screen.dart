import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/feedback.dart';
import '../../core/field.dart';
import '../auth/data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Account & security: change password, delete account (the website's
/// /delete-account page sends app users here).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountState();
}

class _AccountState extends ConsumerState<AccountScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  // One message, shown under the box it is about.
  String? _errCurrent;
  String? _errNext;
  String? _errAgain;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  void _toast(String m) => showToast(context, m);

  Future<void> _change() async {
    FocusScope.of(context).unfocus();
    final current = _current.text.isEmpty
        ? 'Enter your current password.'
        : null;
    final next = _next.text.length < 8
        ? 'The new password needs at least 8 characters.'
        : null;
    final again = _next.text != _again.text
        ? 'The two new passwords do not match.'
        : null;
    if (current != null || next != null || again != null) {
      setState(() {
        _errCurrent = current;
        _errNext = next;
        _errAgain = next == null ? again : null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _errCurrent = _errNext = _errAgain = null;
    });
    try {
      await ref
          .read(authRepoProvider)
          .changePassword(_current.text, _next.text);
      if (!mounted) return;
      Haptics.success();
      _current.clear();
      _next.clear();
      _again.clear();
      setState(() => _busy = false);
      _toast('Password changed');
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      final current = e.firstError('current_password');
      final next = e.firstError('password');
      setState(() {
        _busy = false;
        _errCurrent = current;
        _errNext = next;
        // Anything the server said that belongs to no box goes under the last.
        if (current == null && next == null) _errAgain = e.friendly;
      });
    }
  }

  Future<void> _delete() async {
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteDialog(),
    );
    if (deleted != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // Clearing the session returns to the welcome screen.
    await ref.read(sessionProvider.notifier).clearLocal();
    messenger.showSnackBar(
      const SnackBar(content: Text('Your account has been deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      title: Text(
        'Account & security',
        style: PtgText.display(21, weight: 700),
      ),
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_rounded, color: Ptg.navy),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Text('Change password', style: PtgText.display(20, weight: 700)),
        const SizedBox(height: 6),
        Text(
          'Signed up with Google or Facebook and never set one? Use '
          '"Forgot password" on the sign-in screen first.',
          style: PtgText.body(13, color: Ptg.muted, weight: 700),
        ),
        const SizedBox(height: 14),
        PasswordField(
          controller: _current,
          label: 'Current password',
          errorText: _errCurrent,
        ),
        PasswordField(
          controller: _next,
          label: 'New password',
          newPassword: true,
          errorText: _errNext,
        ),
        PasswordField(
          controller: _again,
          label: 'New password again',
          newPassword: true,
          last: true,
          errorText: _errAgain,
        ),
        ChunkyButton(
          label: 'Change password',
          loading: _busy,
          height: 52,
          onPressed: _change,
        ),
        const SizedBox(height: 40),
        Text('Delete account', style: PtgText.display(20, weight: 700)),
        const SizedBox(height: 6),
        Text(
          'Your name, email, mobile, address and photo are removed and you can '
          'no longer sign in. Certificates already issued can still be verified.',
          style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
        ),
        const SizedBox(height: 14),
        ChunkyButton.secondary(
          label: 'Delete my account',
          icon: Icons.delete_outline_rounded,
          height: 52,
          onPressed: _delete,
        ),
      ],
    ),
  );
}

/// Asks for the password and deletes. Pops true once the account is gone.
class _DeleteDialog extends ConsumerStatefulWidget {
  const _DeleteDialog();

  @override
  ConsumerState<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends ConsumerState<_DeleteDialog> {
  final _pw = TextEditingController();
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_pw.text.isEmpty) {
      setState(() => _err = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await ref.read(authRepoProvider).deleteAccount(_pw.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = e.firstError('password') ?? e.firstError('email') ?? e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: Text('Delete your account?', style: PtgText.display(21)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'This cannot be undone. Enter your password to confirm.',
          style: PtgText.body(14.5, color: Ptg.muted),
        ),
        const SizedBox(height: 14),
        PasswordField(controller: _pw, label: 'Password', last: true),
        if (_err != null)
          Text(
            _err!,
            style: PtgText.body(13.5, color: Ptg.danger, weight: 800),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: Text('Keep account', style: PtgText.body(15, weight: 800)),
      ),
      TextButton(
        onPressed: _busy ? null : _confirm,
        child: Text(
          _busy ? 'Deleting…' : 'Delete forever',
          style: PtgText.body(15, weight: 800, color: Ptg.danger),
        ),
      ),
    ],
  );
}

/// Password box with Show / Hide. [newPassword] tells the phone's password
/// manager to offer a new one; [last] makes the keyboard say "done".
class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.newPassword = false,
    this.last = false,
    this.onSubmitted,
    this.errorText,
  });
  final TextEditingController controller;
  final String label;
  final String? errorText;
  final bool newPassword;
  final bool last;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => PtgField(
    label: label,
    controller: controller,
    obscure: true,
    action: last ? TextInputAction.done : TextInputAction.next,
    autofill: [
      newPassword ? AutofillHints.newPassword : AutofillHints.password,
    ],
    onSubmitted: onSubmitted,
    errorText: errorText,
  );
}
