import 'dart:async';

import 'package:flutter/material.dart';

import 'network/api_exception.dart';
import 'theme.dart';
import 'util/json.dart';

/// "Didn't get the code? Resend" with a countdown, shared by every code step.
///
/// Gentle on the server and the person:
/// - the button is dead until the countdown ends, and while a send is running,
///   so a double tap never sends two mails;
/// - the wait comes from the server (`resend_seconds`), also when it answers
///   "please wait" (429), so the app never guesses a different time;
/// - it never resends by itself, and says where else to look (spam folder).
class ResendCode extends StatefulWidget {
  const ResendCode({
    super.key,
    required this.onResend,
    this.initialSeconds = 45,
    this.onSent,
  });

  /// Sends the code again and returns the seconds to wait before the next one.
  final Future<int> Function() onResend;
  final int initialSeconds;

  /// Called after a successful send (e.g. to clear the typed code).
  final VoidCallback? onSent;

  @override
  State<ResendCode> createState() => ResendCodeState();
}

class ResendCodeState extends State<ResendCode> {
  Timer? _tick;
  late int _wait = widget.initialSeconds;
  bool _busy = false;
  bool _sentAgain = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Starts the countdown again, e.g. after the email was corrected.
  void restart(int seconds, {bool keepError = false}) {
    if (!mounted) return;
    setState(() {
      _wait = seconds;
      if (!keepError) _error = null;
    });
    _start();
  }

  void _start() {
    _tick?.cancel();
    if (_wait <= 0) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait = (_wait - 1).clamp(0, 9999));
      if (_wait == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _send() async {
    if (_wait > 0 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final seconds = await widget.onResend();
      if (!mounted) return;
      _sentAgain = true;
      widget.onSent?.call();
      _busy = false;
      restart(seconds);
    } on ApiException catch (e) {
      if (!mounted) return;
      final server = asInt(e.data['resend_seconds']);
      setState(() {
        _busy = false;
        _error = e.isOffline
            ? 'No internet. Check your connection and try again.'
            : (e.firstError('login') ?? e.firstError('email') ?? e.friendly);
      });
      if (server != null) restart(server, keepError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _wait > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_sentAgain && waiting && _error == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Code sent again. Check your inbox.',
              textAlign: TextAlign.center,
              style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: PtgText.body(14, color: Ptg.danger, weight: 800),
            ),
          ),
        Semantics(
          button: true,
          enabled: !waiting && !_busy,
          child: TextButton(
            onPressed: waiting || _busy ? null : _send,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(
                    waiting
                        ? 'Resend code in ${_fmt(_wait)}'
                        : "Didn't get it? Resend code",
                    style: PtgText.body(
                      15,
                      weight: 800,
                      color: waiting ? Ptg.muted : Ptg.tealDark,
                    ),
                  ),
          ),
        ),
        Text(
          'Not in your inbox? Look in spam or promotions.',
          textAlign: TextAlign.center,
          style: PtgText.body(13, color: Ptg.muted, weight: 700),
        ),
      ],
    );
  }

  static String _fmt(int s) =>
      s >= 60 ? '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}' : '${s}s';
}
