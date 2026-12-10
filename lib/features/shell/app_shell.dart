import 'dart:async';

import '../explore/explore_tab.dart';
import '../../core/network/api_exception.dart';
import '../contests/data/payment_guard.dart';
import '../home/data/dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../certificates/certificates_tab.dart';
import '../contests/presentation/my_contests_tab.dart';
import '../home/home_tab.dart';
import '../auth/sign_in_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../profile/profile_tab.dart';
import '../../core/app_config.dart';
import '../staff/staff_shell.dart';
import 'floating_nav.dart';
import 'gate_screens.dart';

/// Decides the root screen from the session. Signing out (or a 401) swaps the
/// root and clears any screens pushed on top.
class AppGate extends ConsumerWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessionProvider.select((s) => s.signedIn), (was, now) {
      if (was == true && !now) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });
    ref.listen(sessionProvider.select((s) => s.expired), (_, expired) {
      if (expired) {
        showToast(
          context,
          ref.read(sessionProvider).expiredReason ??
              'Your session expired. Please sign in again.',
          duration: const Duration(seconds: 7),
        );
      }
    });
    final block = ref.watch(appBlockProvider).value;
    if (block != null) return BlockedScreen(block);
    final user = ref.watch(sessionProvider.select((s) => s.user));
    if (!ref.watch(sessionProvider.select((s) => s.signedIn)) || user == null) {
      // Staff who signed out go straight to sign in (the intro is for students).
      return ref.read(prefsProvider).getBool(SessionNotifier.staffDeviceKey) ==
              true
          ? const SignInScreen()
          : const OnboardingScreen();
    }
    // Each kind of person gets their own app; the server still decides what
    // every call may do.
    if (user.isParent) return const ParentNoticeScreen();
    if (!user.isStudent) return const StaffShell();
    return user.needsOnboarding
        ? const FinishProfileScreen()
        : const AppShell();
  }
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _i = 0;
  final _built = <int>{0};

  static const _items = [
    (Icons.home_rounded, 'Home'),
    (Icons.explore_rounded, 'Explore'),
    (Icons.flag_rounded, 'My contests'),
    (Icons.workspace_premium_rounded, 'Certificates'),
    (Icons.person_rounded, 'Profile'),
  ];

  void _go(int i) {
    if (i == _i) return;
    Haptics.tap();
    setState(() {
      _i = i;
      _built.add(i);
    });
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverPayment());
  }

  /// A payment that was taken but never confirmed is retried on app start.
  Future<void> _recoverPayment() async {
    String? message;
    try {
      message = await ref.read(retryPendingPaymentProvider)();
      if (message != null) {
        unawaited(ref.read(dashboardProvider.notifier).refresh());
      }
    } on ApiException catch (e) {
      message = e.friendly;
    }
    if (message == null || !mounted) return;
    showToast(context, message, duration: const Duration(seconds: 8));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      HomeTab(
        onOpenContests: () => _go(1),
        onOpenMine: () => _go(2),
        onOpenProfile: () => _go(4),
      ),
      const ExploreTab(),
      MyContestsTab(onBrowse: () => _go(1)),
      CertificatesTab(onBrowse: () => _go(1)),
      ProfileTab(onOpenMine: () => _go(2), onOpenCertificates: () => _go(3)),
    ];
    return Scaffold(
      // Explore is a dark room: the strip behind the floating bar matches it.
      backgroundColor: _i == 1 ? Ptg.room : Ptg.cream,
      // Explore runs behind the floating bar, so there is no seam under it.
      extendBody: _i == 1,
      body: IndexedStack(
        index: _i,
        children: [
          for (var i = 0; i < tabs.length; i++)
            _built.contains(i) ? tabs[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: FloatingNav(items: _items, index: _i, onTap: _go),
    );
  }
}
