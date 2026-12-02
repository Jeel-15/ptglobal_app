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
import '../onboarding/onboarding_screen.dart';
import '../profile/profile_tab.dart';
import '../../core/app_config.dart';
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
        showToast(context, 'Your session expired. Please sign in again.');
      }
    });
    final block = ref.watch(appBlockProvider).value;
    if (block != null) return BlockedScreen(block);
    final signedIn = ref.watch(sessionProvider.select((s) => s.signedIn));
    if (!signedIn) return const OnboardingScreen();
    final incomplete = ref.watch(
      sessionProvider.select((s) => s.user?.needsOnboarding ?? false),
    );
    return incomplete ? const FinishProfileScreen() : const AppShell();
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
      backgroundColor: Ptg.cream,
      body: IndexedStack(
        index: _i,
        children: [
          for (var i = 0; i < tabs.length; i++)
            _built.contains(i) ? tabs[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _FloatingNav(items: _items, index: _i, onTap: _go),
    );
  }
}

/// Floating pill navigation: the active tab grows into a tinted pill with its
/// label (icon-only elsewhere), so the bar stays light and the current place
/// is obvious. Width animates smoothly; the icon pops on selection.
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({
    required this.items,
    required this.index,
    required this.onTap,
  });
  final List<(IconData, String)> items;
  final int index;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 6, 14, 10 + bottom),
      child: Container(
        height: 66,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Ptg.line, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Ptg.navy.withValues(alpha: .12),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final selW = w * .36;
            final otherW = (w - selW) / (items.length - 1);
            return Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  _NavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    selected: i == index,
                    width: i == index ? selW : otherW,
                    onTap: () => onTap(i),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.width,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          width: width,
          decoration: BoxDecoration(
            color: selected ? Ptg.tintTeal : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                key: ValueKey(selected),
                tween: Tween(begin: selected ? .78 : 1, end: 1),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (_, s, child) =>
                    Transform.scale(scale: s, child: child),
                child: Icon(
                  icon,
                  size: 25,
                  color: selected ? Ptg.tealDark : Ptg.muted,
                ),
              ),
              if (selected)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: PtgText.body(
                          13,
                          weight: 850,
                          color: Ptg.tealDark,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
