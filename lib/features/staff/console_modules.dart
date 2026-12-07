import 'package:flutter/material.dart';

import '../../core/session/auth_models.dart';
import 'campus_profile/campus_profile_screen.dart';
import 'campuses/campuses_screen.dart';
import 'contests/contests_screen.dart';
import 'roles/roles_screen.dart';
import 'staff/staff_screen.dart';
import 'students/students_screen.dart';

/// One page of the website's admin console, as the app has it. A module shows
/// only for a person who has its [permission], exactly like the admin menu.
///
/// Adding a module = adding a line here; nothing else decides who sees what.
class ConsoleModule {
  const ConsoleModule({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.group,
    required this.permission,
    required this.open,
  });

  /// Matches the module name in docs/mobile-app/22-ADMIN-ROUTE-MAP.csv.
  final String id;
  final String label;
  final String subtitle;
  final IconData icon;

  /// The heading it sits under in the website's sidebar.
  final String group;
  final String permission;
  final void Function(BuildContext context) open;
}

final consoleModules = <ConsoleModule>[
  ConsoleModule(
    id: 'Students',
    group: 'People',
    label: 'Students',
    subtitle: 'Add, approve, verify and import',
    icon: Icons.groups_rounded,
    permission: 'student.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const StudentsScreen())),
  ),
  ConsoleModule(
    id: 'Staff',
    group: 'People',
    label: 'Staff',
    subtitle: 'Teachers and campus staff',
    icon: Icons.badge_rounded,
    permission: 'staff.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const StaffScreen())),
  ),
  ConsoleModule(
    id: 'Campus roles',
    group: 'People',
    label: 'Campus roles',
    subtitle: 'Roles, permissions and form fields',
    icon: Icons.admin_panel_settings_rounded,
    permission: 'campus_role.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const RolesScreen())),
  ),
  ConsoleModule(
    id: 'Campus profile',
    group: 'Campus',
    label: 'Campus profile',
    subtitle: 'Details and certificate images',
    icon: Icons.apartment_rounded,
    permission: 'campus_profile.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(builder: (_) => const CampusProfileScreen()),
    ),
  ),
  ConsoleModule(
    id: 'Schools',
    group: 'Campus',
    label: 'Schools',
    subtitle: 'Your school and its details',
    icon: Icons.school_rounded,
    permission: 'school.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => const CampusesScreen(kind: 'school'),
      ),
    ),
  ),
  ConsoleModule(
    id: 'Colleges',
    group: 'Campus',
    label: 'Colleges',
    subtitle: 'Your college and its details',
    icon: Icons.account_balance_rounded,
    permission: 'college.view',
    open: (c) => Navigator.of(c).push(
      MaterialPageRoute<void>(
        builder: (_) => const CampusesScreen(kind: 'college'),
      ),
    ),
  ),
  ConsoleModule(
    id: 'Contests',
    group: 'Contests',
    label: 'Contests',
    subtitle: 'Quizzes, essays and art contests',
    icon: Icons.emoji_events_rounded,
    permission: 'contest.view',
    open: (c) => Navigator.of(
      c,
    ).push(MaterialPageRoute<void>(builder: (_) => const ContestsScreen())),
  ),
];

/// The modules this person's role (and own allow overrides) opens.
List<ConsoleModule> modulesFor(AuthUser? user) => [
  for (final m in consoleModules)
    if (user?.can(m.permission) ?? false) m,
];
