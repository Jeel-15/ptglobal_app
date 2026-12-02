import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/resend_code.dart';
import 'data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/session/auth_models.dart';

/// Email OTP step (login answered 403 `otp_required`; the server has already
/// emailed the code). Pops with an [AuthResult] on success.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({
    super.key,
    required this.login,
    required this.email,
    this.purpose = 'register',
    this.password,
  });
  final String login;
  final String email;
  final String purpose;

  /// From the sign-in just tried; lets an unverified student fix a mistyped
  /// email without typing the password again.
  final String? password;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _pip = PipController()..mood = PipMood.thinking;
  final _code = TextEditingController();
  final _focus = FocusNode();
  final _resend = GlobalKey<ResendCodeState>();
  bool _busy = false;
  String? _err;
  late String _login = widget.login;
  late String _email = widget.email;

  bool get _canChangeEmail =>
      widget.purpose == 'register' && (widget.password ?? '').isNotEmpty;

  Future<void> _changeEmail() async {
    var typed = '';
    final next = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        backgroundColor: Colors.white,
        title: Text('Change email', style: PtgText.display(21)),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          onChanged: (v) => typed = v.trim(),
          decoration: const InputDecoration(hintText: 'Correct email'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, typed),
            child: const Text('Send code'),
          ),
        ],
      ),
    );
    if (next == null || next.isEmpty || !mounted) return;
    try {
      final email = await ref
          .read(authRepoProvider)
          .updateOtpEmail(_login, widget.password!, next);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _email = email;
        if (_login.contains('@')) _login = email;
        _err = null;
      });
      _resend.currentState?.restart(45);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _err = e.firstError('email') ?? e.friendly);
    }
  }

  @override
  void initState() {
    super.initState();
    _code.addListener(() {
      setState(() => _err = null);
      if (_code.text.length == 6) _verify();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    _pip.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy || _code.text.length != 6) return;
    setState(() => _busy = true);
    _pip.mood = PipMood.thinking;
    try {
      final r = await ref
          .read(authRepoProvider)
          .verifyOtp(_login, _code.text, purpose: widget.purpose);
      if (!mounted) return;
      Navigator.of(context).pop(r);
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      _pip.mood = PipMood.sad;
      _code.clear();
      setState(() {
        _busy = false;
        _err = e.firstError('otp') ?? e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ptg.cream,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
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
              const SizedBox(height: 8),
              Text('Check your email', style: PtgText.display(28, weight: 700)),
              const SizedBox(height: 8),
              Text(
                'We sent a 6-digit code to\n$_email',
                textAlign: TextAlign.center,
                style: PtgText.body(15.5, color: Ptg.muted),
              ),
              if (_canChangeEmail)
                TextButton(
                  onPressed: _changeEmail,
                  child: Text(
                    'Wrong email? Change it',
                    style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
                  ),
                ),
              const SizedBox(height: 26),
              GestureDetector(
                onTap: _focus.requestFocus,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_code, _focus]),
                  builder: (_, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      // Shrinks on narrow phones instead of being cut off.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 6; i++)
                              Container(
                                width: 46,
                                height: 58,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _err != null
                                        ? Ptg.danger
                                        : (_focus.hasFocus &&
                                              i ==
                                                  _code.text.length.clamp(0, 5))
                                        ? Ptg.teal
                                        : Ptg.line,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  i < _code.text.length ? _code.text[i] : '',
                                  style: PtgText.display(26, weight: 700),
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Real input, invisible, so paste / SMS autofill work.
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0,
                          child: TextField(
                            controller: _code,
                            focusNode: _focus,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(counterText: ''),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_err != null) ...[
                const SizedBox(height: 14),
                Text(
                  _err!,
                  textAlign: TextAlign.center,
                  style: PtgText.body(14, color: Ptg.danger, weight: 800),
                ),
              ],
              const SizedBox(height: 28),
              ChunkyButton(
                label: 'Verify',
                loading: _busy,
                onPressed: _code.text.length == 6 ? _verify : null,
              ),
              const SizedBox(height: 14),
              ResendCode(
                key: _resend,
                onResend: () => ref
                    .read(authRepoProvider)
                    .requestOtp(_login, purpose: widget.purpose),
                onSent: () => setState(() {
                  _code.clear();
                  _err = null;
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
