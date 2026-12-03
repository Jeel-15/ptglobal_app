import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'console_modules.dart';
import 'ui/admin_theme.dart';
import 'ui/admin_widgets.dart';

/// The admin console's menu: the pages this role may open, under the same
/// headings the website's sidebar uses.
class ManageTab extends ConsumerWidget {
  const ManageTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modules = modulesFor(
      ref.watch(sessionProvider.select((s) => s.user)),
    );
    final groups = <String>{for (final m in modules) m.group};
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const AdmHero(
            title: 'Manage',
            subtitle: 'Everything your role can open',
            leading: SizedBox(width: 14),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final g in groups) ...[
                  AdmHeading(g),
                  for (final (i, m)
                      in modules.where((m) => m.group == g).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AdmReveal(order: i, child: _Module(m)),
                    ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Only the pages your role is allowed to open are listed.',
                  textAlign: TextAlign.center,
                  style: AdmText.small(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Module extends StatelessWidget {
  const _Module(this.m);
  final ConsoleModule m;

  @override
  Widget build(BuildContext context) => AdmPanel(
    children: [
      InkWell(
        onTap: () => m.open(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              AdmIconTile(m.icon, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.label, style: AdmText.title()),
                    Text(m.subtitle, style: AdmText.small()),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: Adm.muted),
            ],
          ),
        ),
      ),
    ],
  );
}
