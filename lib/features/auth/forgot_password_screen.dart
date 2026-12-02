import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/field.dart';
import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/resend_code.dart';
import '../../core/util/json.dart';
import 'data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Forgot password in three steps on one screen:
/// email -> 6-digit code (S1 otp/verify purpose=reset) -> new password.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.email});
  final String? email;

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email ?? '');
  final _code = TextEditingController();
  final _pw = TextEditingController();
  final _pip = PipController()..mood = PipMood.thinking;
  int _step = 0; // 0 email, 1 code, 2 password, 3 done
  bool _busy = false;
  String? _err;
  int _resendSeconds = 45;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pw.dispose();
    _pip.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Object?> Function() job, int next) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final result = await job();
      if (result is int) _resendSeconds = result;
      if (!mounted) return;
      Haptics.success();
      setState(() {
        _step = next;
        _busy = false;
        _pip.mood = next == 3 ? PipMood.cheer : PipMood.thinking;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      // "Please wait": a code was already sent to this email a moment ago, so
      // go on to the code step instead of showing an error.
      final wait = asInt(e.data['resend_seconds']);
      if (e.code == 'otp_resend_wait' && wait != null && next == 1) {
        _resendSeconds = wait;
        setState(() {
          _step = next;
          _busy = false;
        });
        return;
      }
      Haptics.error();
      setState(() {
        _busy = false;
        _pip.mood = PipMood.sad;
        _err =
            e.firstError('email') ??
            e.firstError('otp') ??
            e.firstError('password') ??
            e.friendly;
      });
    }
  }

  /// The step's main action; the button and the keyboard's "done" both use it.
  void _submit() {
    if (_busy) return;
    final repo = ref.read(authRepoProvider);
    final email = _email.text.trim();
    switch (_step) {
      case 0:
        _run(() => repo.forgotPassword(email), 1);
      case 1:
        if (_code.text.trim().length == 6) {
          _run(() => repo.verifyResetOtp(email, _code.text.trim()), 2);
        }
      case 2:
        _run(() => repo.resetPassword(email, _pw.text), 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(authRepoProvider);
    // For the text below only. Buttons must read the field when tapped: typing
    // does not rebuild this screen, so a value captured here can be stale.
    final email = _email.text.trim();
    final titles = [
      'Forgot password?',
      'Enter the code',
      'New password',
      'All set!',
    ];
    final bodies = [
      "Enter your account email and we'll send a 6-digit code.",
      'We sent a code to $email.',
      'Choose a new password (at least 8 characters).',
      'Your password was changed. Sign in with the new one.',
    ];
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: Ptg.navy),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 24),
          child: Column(
            children: [
              Pip(controller: _pip, size: 150),
              Text(titles[_step], style: PtgText.display(28, weight: 700)),
              const SizedBox(height: 8),
              Text(
                bodies[_step],
                textAlign: TextAlign.center,
                style: PtgText.body(15.5, color: Ptg.muted),
              ),
              const SizedBox(height: 24),
              if (_step == 0)
                _field(
                  _email,
                  'Email',
                  Icons.mail_rounded,
                  TextInputType.emailAddress,
                ),
              if (_step == 1)
                _field(
                  _code,
                  '6-digit code',
                  Icons.pin_rounded,
                  TextInputType.number,
                  digits: 6,
                ),
              if (_step == 2)
                _field(
                  _pw,
                  'New password',
                  Icons.lock_rounded,
                  TextInputType.visiblePassword,
                  obscure: true,
                ),
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _err!,
                    textAlign: TextAlign.center,
                    style: PtgText.body(14, color: Ptg.danger, weight: 800),
                  ),
                ),
              const SizedBox(height: 24),
              if (_step == 0)
                ChunkyButton(
                  label: 'Send code',
                  loading: _busy,
                  onPressed: _submit,
                ),
              if (_step == 1) ...[
                ChunkyButton(
                  label: 'Verify',
                  loading: _busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: 10),
                ResendCode(
                  initialSeconds: _resendSeconds,
                  onResend: () => repo.forgotPassword(_email.text.trim()),
                  onSent: () => setState(() {
                    _code.clear();
                    _err = null;
                  }),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _step = 0;
                    _code.clear();
                    _err = null;
                  }),
                  child: Text(
                    'Wrong email? Change it',
                    style: PtgText.body(14.5, weight: 800, color: Ptg.muted),
                  ),
                ),
              ],
              if (_step == 2)
                ChunkyButton(
                  label: 'Change password',
                  loading: _busy,
                  onPressed: _submit,
                ),
              if (_step == 3)
                ChunkyButton(
                  label: 'Back to sign in',
                  onPressed: () => Navigator.of(context).pop(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String hint,
    IconData icon,
    TextInputType type, {
    int? digits,
    bool obscure = false,
  }) => PtgField(
    label: hint,
    controller: c,
    keyboard: type,
    prefix: Icon(icon, color: Ptg.muted),
    digits: digits,
    obscure: obscure,
    action: TextInputAction.done,
    onSubmitted: (_) => _submit(),
    autofill: switch (type) {
      TextInputType.emailAddress => const [AutofillHints.email],
      TextInputType.visiblePassword => const [AutofillHints.newPassword],
      _ => const [AutofillHints.oneTimeCode],
    },
    bottom: 0,
  );
}
