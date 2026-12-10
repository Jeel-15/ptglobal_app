import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets.dart';
import 'console_modules.dart';
import 'jury/jury_desk_tab.dart';
import 'manage_tab.dart';
import 'staff_home_tab.dart';
import 'staff_profile_tab.dart';
import 'ui/admin_theme.dart';

/// The app for school and college staff (Principal, Teacher, HOD, Professor,
/// campus admins...). It follows the website's **admin console**: Dashboard, a
/// Manage menu with one tile per page the role's permissions open, and Profile.
/// The website's student pages (Explore, Educator Speaks, contests) are not
/// part of it.
class StaffShell extends ConsumerStatefulWidget {
  const StaffShell({super.key});

  @override
  ConsumerState<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends ConsumerState<StaffShell> {
  int _i = 0;
  final _built = <int>{0};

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
  }

  @override
  Widget build(BuildContext context) {
    final hasModules = modulesFor(
      ref.watch(sessionProvider.select((s) => s.user)),
    ).isNotEmpty;
    // Screens and labels come from one list, so they cannot get out of step.
    final tabs = <(IconData, IconData, String, Widget)>[
      (
        Icons.space_dashboard_outlined,
        Icons.space_dashboard_rounded,
        'Dashboard',
        const StaffHomeTab(),
      ),
      if (ref.watch(sessionProvider.select((s) => s.user?.isJuror ?? false)))
        (
          Icons.gavel_outlined,
          Icons.gavel_rounded,
          'Jury',
          const JuryDeskTab(),
        ),
      if (hasModules)
        (
          Icons.widgets_outlined,
          Icons.widgets_rounded,
          'Manage',
          const ManageTab(),
        ),
      (
        Icons.person_outline_rounded,
        Icons.person_rounded,
        'Profile',
        const StaffProfileTab(),
      ),
    ];
    final index = _i.clamp(0, tabs.length - 1);
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: [
          for (var i = 0; i < tabs.length; i++)
            _built.contains(i) ? tabs[i].$4 : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Adm.surface,
          boxShadow: [
            BoxShadow(
              color: Color(0x17142150),
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: _go,
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: Icon(t.$1),
                selectedIcon: Icon(t.$2),
                label: t.$3,
              ),
          ],
        ),
      ),
    );
  }
}
