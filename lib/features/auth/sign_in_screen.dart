import 'dart:async';
import 'dart:math' as math;
import '../../dev/dev_trigger.dart';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

import '../../core/config/env.dart';
import '../../core/pip.dart';
import '../../core/feedback.dart';
import 'data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../../core/session/auth_models.dart';
import 'google_button.dart';
import 'sign_up_screen.dart';
import 'forgot_password_screen.dart';
import 'otp_screen.dart';

/// Sign in. Pip is the form's feedback channel:
///  - email focused  -> eyes follow the text as you type
///  - password       -> covers eyes (peeks when "show" is on)
///  - submitting     -> thinks; success -> cheers + confetti; failure -> sad + shake
/// Real auth: POST /auth/login; 403 otp_required -> OtpScreen.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.track});
  final int? track;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen>
    with TickerProviderStateMixin {
  final _pip = PipController();
  final _id = TextEditingController();
  final _pw = TextEditingController();
  final _idFocus = FocusNode();
  final _pwFocus = FocusNode();
  final _confetti = GlobalKey<ConfettiBurstState>();
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  bool _show = false;
  bool _loading = false;
  String? _idErr, _pwErr, _apiErr;
  Timer? _moodTimer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    _idFocus.addListener(_sync);
    _pwFocus.addListener(_sync);
    _id.addListener(_sync);
    _pip.mood = PipMood.hello;
    _moodTimer = Timer(const Duration(milliseconds: 1900), _sync);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _enter.value = 1;
      } else {
        _enter.forward();
      }
    });
  }

  @override
  void dispose() {
    _moodTimer?.cancel();
    _enter.dispose();
    _shake.dispose();
    _id.dispose();
    _pw.dispose();
    _idFocus.dispose();
    _pwFocus.dispose();
    _pip.dispose();
    super.dispose();
  }

  bool get _looksValid {
    final v = _id.text.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v) ||
        RegExp(r'^\+?\d{10,13}$').hasMatch(v);
  }

  void _sync() {
    if (!mounted || _done) return;
    if (_loading) {
      _pip.mood = PipMood.thinking;
      _pip.lookAt(const Offset(.6, -.8));
    } else if (_pwFocus.hasFocus) {
      _pip.mood = _show ? PipMood.peek : PipMood.shy;
      _pip.lookAt(null);
    } else if (_idFocus.hasFocus) {
      final x = (-.85 + (_id.text.length / 24) * 1.7).clamp(-.85, .85);
      _pip.mood = _looksValid ? PipMood.happy : PipMood.idle;
      _pip.lookAt(Offset(x, .55));
    } else {
      _pip.mood = PipMood.idle;
      _pip.lookAt(null);
    }
  }

  void _fail(String? api) {
    _shake.forward(from: 0);
    Haptics.error();
    _pip.mood = PipMood.sad;
    _pip.lookAt(const Offset(0, .6));
    _moodTimer?.cancel();
    _moodTimer = Timer(const Duration(milliseconds: 1700), _sync);
    setState(() => _apiErr = api);
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    final idEmpty = _id.text.trim().isEmpty;
    final pwEmpty = _pw.text.isEmpty;
    setState(() {
      _idErr = idEmpty ? 'Enter your email or mobile number' : null;
      _pwErr = pwEmpty ? 'Enter your password' : null;
      _apiErr = null;
    });
    if (idEmpty || pwEmpty) {
      _fail(null);
      return;
    }
    setState(() => _loading = true);
    _sync();
    final login = _id.text.trim();
    try {
      final r = await ref.read(authRepoProvider).login(login, _pw.text);
      if (!mounted) return;
      setState(() => _loading = false);
      await _celebrate(r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (e.code == 'otp_required') {
        final r = await Navigator.of(context).push<AuthResult>(
          FadeUpRoute(
            builder: (_) => OtpScreen(
              login: login,
              password: _pw.text,
              purpose: asStr(e.data['purpose']) ?? 'register',
              email: asStr(e.data['email']) ?? login,
            ),
          ),
        );
        if (r != null && mounted) await _celebrate(r);
        return;
      }
      _fail(
        e.kind == ApiErrorKind.validation
            ? (e.firstError('password') ?? e.firstError('login') ?? e.message)
            : e.friendly,
      );
    }
  }

  Future<void> _createAccount() async {
    final config = ref.read(appConfigProvider).value ?? const {};
    // The server can switch app sign-up off; the website stays available.
    if (asMap(config['features'])['sign_up'] == false) {
      final ok = await launchUrl(
        Uri.parse(Env.webUrl('/sign-up')),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) _toast('Could not open the sign-up page.');
      return;
    }
    await Navigator.of(context).push(
      FadeUpRoute(builder: (_) => SignUpScreen(school: widget.track == 0)),
    );
  }

  Future<void> _celebrate(AuthResult r) async {
    _done = true;
    _pip.mood = PipMood.cheer;
    _pip.lookAt(null);
    Haptics.success();
    _confetti.currentState?.fire(origin: const Offset(.5, .26));
    await Future<void>.delayed(const Duration(milliseconds: 1250));
    if (!mounted) return;
    // Storing the session flips AppGate (below us) to the shell; then we pop
    // back to it.
    await ref.read(sessionProvider.notifier).signIn(r);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _toast(String msg) => showToast(context, msg);

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    final compact = kb > 0;
    return Scaffold(
      backgroundColor: Ptg.cream,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Ptg.tintTeal, Ptg.cream],
                  stops: [0, .5],
                ),
              ),
            ),
          ),
          SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusScope.of(context).unfocus(),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _topRow(),
                    _stage(compact),
                    Stagger(
                      animation: _enter,
                      start: .22,
                      child: Column(
                        children: [
                          Text(
                            'Welcome back',
                            textAlign: TextAlign.center,
                            style: PtgText.display(
                              compact ? 28 : 34,
                              weight: 700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            // A phone that last signed in a school or college
                            // person is not told about contests and ranks.
                            ref
                                        .read(prefsProvider)
                                        .getBool(
                                          SessionNotifier.staffDeviceKey,
                                        ) ==
                                    true
                                ? 'Sign in to your campus console.'
                                : 'Your contests, ranks and certificates are waiting.',
                            textAlign: TextAlign.center,
                            style: PtgText.body(
                              15.5,
                              color: Ptg.muted,
                              weight: 600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    AnimatedBuilder(
                      animation: _shake,
                      builder: (_, child) {
                        final v = _shake.value;
                        final dx = math.sin(v * math.pi * 7) * (1 - v) * 11;
                        return Transform.translate(
                          offset: Offset(dx, 0),
                          child: child,
                        );
                      },
                      child: Column(
                        children: [
                          Stagger(
                            animation: _enter,
                            start: .32,
                            child: _Field(
                              controller: _id,
                              focus: _idFocus,
                              label: 'Email or mobile number',
                              icon: Icons.alternate_email_rounded,
                              error: _idErr,
                              keyboard: TextInputType.emailAddress,
                              action: TextInputAction.next,
                              onChanged: (_) {
                                if (_idErr != null || _apiErr != null) {
                                  setState(() {
                                    _idErr = null;
                                    _apiErr = null;
                                  });
                                }
                              },
                              onSubmit: (_) => _pwFocus.requestFocus(),
                              autofill: const [
                                AutofillHints.username,
                                AutofillHints.email,
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Stagger(
                            animation: _enter,
                            start: .40,
                            child: _Field(
                              controller: _pw,
                              focus: _pwFocus,
                              label: 'Password',
                              icon: Icons.lock_rounded,
                              error: _pwErr,
                              obscure: !_show,
                              action: TextInputAction.done,
                              onChanged: (_) {
                                if (_pwErr != null || _apiErr != null) {
                                  setState(() {
                                    _pwErr = null;
                                    _apiErr = null;
                                  });
                                }
                              },
                              onSubmit: (_) => _submit(),
                              autofill: const [AutofillHints.password],
                              trailing: IconButton(
                                tooltip: _show
                                    ? 'Hide password'
                                    : 'Show password',
                                onPressed: () {
                                  Haptics.tap();
                                  setState(() => _show = !_show);
                                  _sync();
                                },
                                icon: Icon(
                                  _show
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: Ptg.muted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedSize(
                      duration: Ptg.base,
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _apiErr == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: _ErrorBanner(message: _apiErr!),
                            ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          FadeUpRoute(
                            builder: (_) => ForgotPasswordScreen(
                              email: _id.text.contains('@')
                                  ? _id.text.trim()
                                  : null,
                            ),
                          ),
                        ),
                        child: Text(
                          'Forgot password?',
                          style: PtgText.body(
                            14.5,
                            color: Ptg.tealDark,
                            weight: 800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Stagger(
                      animation: _enter,
                      start: .50,
                      child: ChunkyButton(
                        label: 'Sign in',
                        loading: _loading,
                        onPressed: _submit,
                      ),
                    ),
                    GoogleButton(
                      enabled: !_loading,
                      onSession: _celebrate,
                      onNewStudent: (draft) => Navigator.of(context).push(
                        FadeUpRoute(
                          builder: (_) => SignUpScreen(
                            school: widget.track == 0,
                            social: draft,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Stagger(
                      animation: _enter,
                      start: .58,
                      child: Row(
                        children: [
                          const Expanded(
                            child: Divider(color: Ptg.line, thickness: 2),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'NEW HERE?',
                              style: PtgText.display(
                                12.5,
                                color: Ptg.muted,
                                weight: 700,
                                spacing: 1.2,
                              ),
                            ),
                          ),
                          const Expanded(
                            child: Divider(color: Ptg.line, thickness: 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Stagger(
                      animation: _enter,
                      start: .64,
                      child: ChunkyButton.secondary(
                        label: 'Create account',
                        onPressed: _createAccount,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Stagger(
                      animation: _enter,
                      start: .72,
                      child: Text(
                        'By continuing you agree to our Terms and Privacy Policy.',
                        textAlign: TextAlign.center,
                        style: PtgText.body(
                          12.5,
                          color: Ptg.muted,
                          weight: 600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(child: ConfettiBurst(key: _confetti)),
        ],
      ),
    );
  }

  Widget _topRow() => SizedBox(
    height: 48,
    child: Row(
      children: [
        if (Navigator.of(context).canPop())
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: Ptg.muted,
            ),
          ),
        const Spacer(),
        TextButton.icon(
          onPressed: () => _toast('Support: help@ptglobaledu.com'),
          icon: const Icon(
            Icons.help_outline_rounded,
            size: 19,
            color: Ptg.muted,
          ),
          label: Text(
            'Help',
            style: PtgText.body(14.5, color: Ptg.muted, weight: 800),
          ),
        ),
      ],
    ),
  );

  Widget _stage(bool compact) {
    return Stagger(
      animation: _enter,
      start: 0,
      end: .45,
      dy: -18,
      child: AnimatedContainer(
        duration: Ptg.emphasis,
        curve: Curves.easeOutCubic,
        height: compact ? 128 : 236,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _StagePainter(compact: compact)),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: DevTapTrigger(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: Pip(controller: _pip, size: 200),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft platform + orbiting dots behind Pip.
class _StagePainter extends CustomPainter {
  _StagePainter({required this.compact});
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * .52);
    final r = size.height * .46;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Ptg.teal.withValues(alpha: .18),
            Ptg.teal.withValues(alpha: .0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.2)),
    );
    final dots = [
      (-.62, -.25, 7.0, Ptg.orange),
      (.66, -.35, 5.0, Ptg.teal),
      (-.78, .25, 5.0, Ptg.teal),
      (.74, .22, 8.0, Ptg.orangeLight),
      (.30, -.75, 4.0, Ptg.navy),
    ];
    for (final d in dots) {
      canvas.drawCircle(
        Offset(c.dx + d.$1 * size.width * .46, c.dy + d.$2 * size.height * .5),
        d.$3,
        Paint()..color = d.$4.withValues(alpha: .55),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) => old.compact != compact;
}

class _Field extends StatefulWidget {
  const _Field({
    required this.controller,
    required this.focus,
    required this.label,
    required this.icon,
    this.error,
    this.obscure = false,
    this.keyboard,
    this.action,
    this.onChanged,
    this.onSubmit,
    this.trailing,
    this.autofill,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String label;
  final IconData icon;
  final String? error;
  final bool obscure;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmit;
  final Widget? trailing;
  final Iterable<String>? autofill;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_r);
  }

  void _r() => setState(() {});

  @override
  void dispose() {
    widget.focus.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = widget.focus.hasFocus;
    final hasErr = widget.error != null;
    final border = hasErr ? Ptg.danger : (focused ? Ptg.teal : Ptg.line);
    final shadow = hasErr
        ? Ptg.dangerDark.withValues(alpha: .35)
        : (focused ? Ptg.tealDark.withValues(alpha: .35) : Ptg.line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: Ptg.base,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: 2.2),
            boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 4),
                child: AnimatedSwitcher(
                  duration: Ptg.fast,
                  child: Icon(
                    widget.icon,
                    key: ValueKey(focused),
                    color: hasErr
                        ? Ptg.danger
                        : (focused ? Ptg.teal : Ptg.muted),
                    size: 22,
                  ),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: widget.focus,
                  obscureText: widget.obscure,
                  keyboardType: widget.keyboard,
                  textInputAction: widget.action,
                  autofillHints: widget.autofill,
                  autocorrect: false,
                  enableSuggestions: !widget.obscure,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmit,
                  style: PtgText.body(17, weight: 700),
                  decoration: InputDecoration(
                    labelText: widget.label,
                    labelStyle: PtgText.body(16, color: Ptg.muted, weight: 600),
                    floatingLabelStyle: PtgText.body(
                      14,
                      color: hasErr ? Ptg.danger : Ptg.tealDark,
                      weight: 800,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 16,
                    ),
                  ),
                ),
              ),
              if (widget.trailing != null) widget.trailing!,
            ],
          ),
        ),
        AnimatedSize(
          duration: Ptg.base,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: hasErr
              ? Padding(
                  padding: const EdgeInsets.only(top: 6, left: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_rounded,
                        size: 16,
                        color: Ptg.danger,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          widget.error!,
                          style: PtgText.body(
                            13,
                            color: Ptg.dangerDark,
                            weight: 700,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Ptg.dangerTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Ptg.danger.withValues(alpha: .4), width: 2),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Ptg.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: PtgText.body(14, color: Ptg.dangerDark, weight: 700),
            ),
          ),
        ],
      ),
    ),
  );
}
