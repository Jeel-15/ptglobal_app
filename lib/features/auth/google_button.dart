import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/network/api_exception.dart';
import 'data/auth_repository.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../../core/session/auth_models.dart';
import 'data/social_sign_in.dart';

/// A Google / Facebook sign-in that has no account yet.
class SocialDraft {
  const SocialDraft({
    required this.provider,
    required this.token,
    required this.name,
    required this.email,
  });
  final String provider;
  final String token;
  final String name;
  final String email;
}

/// "Continue with Google", as on the website's sign-in and sign-up pages.
/// Shows nothing unless Admin > Settings has Google switched on. Errors are
/// always shown under the button: a tap must never do nothing silently.
class GoogleButton extends ConsumerStatefulWidget {
  const GoogleButton({
    super.key,
    required this.onSession,
    required this.onNewStudent,
    this.enabled = true,
  });
  final Future<void> Function(AuthResult session) onSession;
  final Future<void> Function(SocialDraft draft) onNewStudent;
  final bool enabled;

  @override
  ConsumerState<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends ConsumerState<GoogleButton> {
  bool _busy = false;
  String? _err;

  String? _clientId(Map<String, dynamic> config) {
    final on = asMap(config['features'])['social_login'];
    if (on is! List || !on.contains('google')) return null;
    return asStr(asMap(config['social'])['google_client_id']);
  }

  Future<void> _go(String clientId) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final token = await ref.read(googleTokenProvider)(clientId);
      if (token == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final r = await ref.read(authRepoProvider).socialLogin('google', token);
      if (!mounted) return;
      setState(() => _busy = false);
      if (r.session != null) {
        await widget.onSession(r.session!);
      } else {
        await widget.onNewStudent(
          SocialDraft(
            provider: 'google',
            token: token,
            name: r.name,
            email: r.email,
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      Haptics.error();
      setState(() {
        _busy = false;
        _err = e.kind == ApiErrorKind.unknown ? e.message : e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientId = _clientId(ref.watch(appConfigProvider).value ?? const {});
    if (clientId == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          ChunkyButton.secondary(
            label: _busy ? 'Opening Google…' : 'Continue with Google',
            height: 52,
            onPressed: widget.enabled && !_busy ? () => _go(clientId) : null,
          ),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _err!,
                textAlign: TextAlign.center,
                style: PtgText.body(13.5, color: Ptg.danger, weight: 800),
              ),
            ),
        ],
      ),
    );
  }
}
