import 'package:flutter/material.dart';

import '../../core/session/auth_models.dart';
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
];

/// The modules this person's role (and own allow overrides) opens.
List<ConsoleModule> modulesFor(AuthUser? user) => [
  for (final m in consoleModules)
    if (user?.can(m.permission) ?? false) m,
];
