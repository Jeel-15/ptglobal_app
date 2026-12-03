import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../profile/edit_profile_screen.dart';
import '../profile/profile_repository.dart';

/// Full screen with Pip, a message and the way forward.
class _GateLayout extends StatefulWidget {
  const _GateLayout({
    required this.title,
    required this.message,
    required this.children,
    this.mood = PipMood.thinking,
  });
  final String title;
  final String message;
  final List<Widget> children;
  final PipMood mood;

  @override
  State<_GateLayout> createState() => _GateLayoutState();
}

class _GateLayoutState extends State<_GateLayout> {
  late final _pip = PipController()..mood = widget.mood;

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Pip(controller: _pip, size: 160),
              const SizedBox(height: 12),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: PtgText.display(27, weight: 700),
              ),
              const SizedBox(height: 10),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: PtgText.body(15.5, color: Ptg.muted),
              ),
              const SizedBox(height: 28),
              ...widget.children,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Update required, or maintenance.
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen(this.block, {super.key});
  final AppBlock block;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _GateLayout(
    title: block.maintenance ? 'Back soon' : 'Update the app',
    message: block.message,
    children: [
      if (block.maintenance)
        ChunkyButton(
          label: 'Try again',
          onPressed: () {
            ref.invalidate(appConfigProvider);
            ref.invalidate(appBlockProvider);
          },
        )
      else if (block.storeUrl != null)
        ChunkyButton(
          label: 'Update now',
          onPressed: () => launchUrl(
            Uri.parse(block.storeUrl!),
            mode: LaunchMode.externalApplication,
          ),
        )
      else
        Text(
          'Open the Play Store and update PTGLOBALEDU.',
          textAlign: TextAlign.center,
          style: PtgText.body(14, weight: 800),
        ),
    ],
  );
}

/// Same gate as the website: campus details must be complete before contests.
class FinishProfileScreen extends ConsumerStatefulWidget {
  const FinishProfileScreen({super.key});

  @override
  ConsumerState<FinishProfileScreen> createState() => _FinishState();
}

class _FinishState extends ConsumerState<FinishProfileScreen> {
  bool _busy = false;
  String? _err;

  Future<void> _complete() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final data = await ref.read(profileRepoProvider).get();
      if (!mounted) return;
      setState(() => _busy = false);
      // Completed elsewhere (e.g. on the website): carry on.
      await ref.read(sessionProvider.notifier).updateUser(data.user);
      if (!mounted || !data.user.needsOnboarding) return;
      await Navigator.of(
        context,
      ).push<bool>(FadeUpRoute(builder: (_) => EditProfileScreen(data: data)));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err = e.friendly;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _GateLayout(
    mood: PipMood.hello,
    title: 'One last step',
    message:
        'Add your school or college details so we can show the contests meant for you.',
    children: [
      if (_err != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            _err!,
            textAlign: TextAlign.center,
            style: PtgText.body(14, color: Ptg.danger, weight: 800),
          ),
        ),
      ChunkyButton(
        label: 'Complete profile',
        loading: _busy,
        onPressed: _complete,
      ),
      const SizedBox(height: 12),
      TextButton(
        onPressed: () => ref.read(sessionProvider.notifier).signOut(),
        child: Text(
          'Sign out',
          style: PtgText.body(15, weight: 800, color: Ptg.muted),
        ),
      ),
    ],
  );
}

/// A parent signed in. The website has no parent portal yet, so there is
/// nothing to show: say so kindly instead of showing student screens.
class ParentNoticeScreen extends ConsumerWidget {
  const ParentNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _GateLayout(
    title: 'Parent access is coming soon',
    message:
        'Following your child on the app is not ready yet. For now, your '
        "child's own account shows their contests, results and certificates.",
    mood: PipMood.shy,
    children: [
      ChunkyButton(
        label: 'Sign out',
        onPressed: () => ref.read(sessionProvider.notifier).signOut(),
      ),
    ],
  );
}
