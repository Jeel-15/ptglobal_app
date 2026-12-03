import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback.dart';
import '../../core/paged.dart';
import '../../core/providers.dart';
import '../../core/session/auth_models.dart';
import '../../core/ui.dart';
import 'staff_data.dart';
import 'students/student_detail_screen.dart';
import 'students/student_form_screen.dart';
import 'students/student_import_screen.dart';
import 'students/students_data.dart';
import 'students/students_screen.dart';
import 'ui/admin_theme.dart';
import 'ui/admin_widgets.dart';

/// Dashboard for school and college staff: who and where, what is waiting for
/// them, then the website's admin dashboard for this role (only when the role
/// has `dashboard.view`).
class StaffHomeTab extends ConsumerWidget {
  const StaffHomeTab({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(staffProfileProvider);
    ref.invalidate(staffDashboardProvider);
    ref.invalidate(studentSummaryProvider);
    try {
      await ref.read(staffProfileProvider.future);
    } catch (_) {
      // The panels below show their own error and retry.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider.select((s) => s.user));
    final profile = ref.watch(staffProfileProvider);
    final showDash = user?.can('dashboard.view') ?? false;
    final dash = showDash ? ref.watch(staffDashboardProvider) : null;
    final students = user?.can('student.view') ?? false;
    return Scaffold(
      body: RefreshIndicator(
        edgeOffset: MediaQuery.paddingOf(context).top,
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            _Welcome(user: user, profile: profile),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (students) const _Students(),
                  if (dash != null)
                    _Dashboard(
                      dash: dash,
                      onRetry: () => ref.invalidate(staffDashboardProvider),
                    )
                  else ...[
                    const SizedBox(height: 18),
                    AdmPanel(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Row(
                          children: [
                            const AdmIconTile(Icons.insights_rounded),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Your role has no dashboard. The pages your '
                                'role can open will show up here as they are '
                                'added to the app.',
                                style: AdmText.small(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The navy band: greeting, role and campus.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.user, required this.profile});
  final AuthUser? user;
  final AsyncValue<StaffProfile> profile;

  @override
  Widget build(BuildContext context) {
    final p = profile.value;
    final hour = DateTime.now().hour;
    final hello = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    const soft = Adm.onNavySoft;
    return AdmHero(
      leading: const SizedBox(width: 14),
      title: 'PTGLOBALEDU',
      subtitle: 'Campus console',
      bottom: 20,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AdmAvatar(
                  user?.name ?? '',
                  url: user?.avatarUrl,
                  size: 52,
                  ring: true,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$hello, ${user?.firstName ?? 'there'}',
                        style: AdmText.hero().copyWith(fontSize: 21),
                      ),
                      Text(
                        p?.roleLabel ?? user?.role ?? 'Staff',
                        style: AdmText.strong(soft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(Adm.radius),
                border: Border.all(color: const Color(0x29FFFFFF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (p == null && profile.isLoading)
                    Text('Loading your campus…', style: AdmText.small(soft))
                  else if (p == null || p.campuses.isEmpty)
                    Text(
                      'No school or college linked yet.',
                      style: AdmText.small(soft),
                    )
                  else
                    for (final c in p.campuses)
                      Row(
                        children: [
                          Icon(
                            c.isCollege
                                ? Icons.account_balance_rounded
                                : Icons.school_rounded,
                            size: 22,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  style: AdmText.strong(Colors.white),
                                ),
                                if (c.line.isNotEmpty)
                                  Text(c.line, style: AdmText.small(soft)),
                              ],
                            ),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// For a person who may see students: shortcuts, where everyone stands, and
/// who is waiting for approval.
class _Students extends ConsumerWidget {
  const _Students();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(studentSummaryProvider);
    final page = summary.value;
    final counts =
        page?.extra['counts'] as StudentCounts? ?? const StudentCounts();
    final can = page?.extra['can'] as StudentListCan? ?? const StudentListCan();

    Future<void> open(Widget screen) async {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => screen));
      if (context.mounted) ref.invalidate(studentSummaryProvider);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        AdmReveal(
          child: AdmPanel(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AdmAction(
                      icon: Icons.groups_rounded,
                      label: 'All students',
                      onTap: () => open(const StudentsScreen()),
                    ),
                  ),
                  if (can.create)
                    Expanded(
                      child: AdmAction(
                        icon: Icons.person_add_alt_1_rounded,
                        label: 'Add student',
                        onTap: () => open(const StudentFormScreen()),
                      ),
                    ),
                  if (can.import)
                    Expanded(
                      child: AdmAction(
                        icon: Icons.upload_file_rounded,
                        label: 'Import CSV',
                        onTap: () => open(const StudentImportScreen()),
                      ),
                    ),
                  Expanded(
                    child: AdmAction(
                      icon: Icons.pending_actions_rounded,
                      label: 'Approvals',
                      onTap: () =>
                          open(const StudentsScreen(initialTab: 'pending')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (page == null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: summary.hasError
                ? StateMessage.error(
                    asApiError(summary.error, 'Could not load students.'),
                    onRetry: () => ref.invalidate(studentSummaryProvider),
                    compact: true,
                  )
                : const AdmLoading(rows: 2),
          )
        else ...[
          const AdmHeading('Your students'),
          AdmReveal(
            order: 1,
            child: AdmPanel(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AdmCount(counts.all, style: AdmText.figure()),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text('in total', style: AdmText.small()),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AdmStatusBar(
                  parts: [
                    ('Approved', counts.approved, Adm.okMark),
                    ('Pending', counts.pending, Adm.warnMark),
                    ('Rejected', counts.rejected, Adm.badMark),
                  ],
                ),
              ],
            ),
          ),
          if (page.items.isNotEmpty) ..._waiting(page, counts, open),
        ],
      ],
    );
  }

  List<Widget> _waiting(
    PageResult<StudentRow> page,
    StudentCounts counts,
    Future<void> Function(Widget) open,
  ) => [
    AdmHeading(
      'Waiting for approval',
      trailing: AdmBadge('${counts.pending}', tone: AdmTone.warn),
    ),
    AdmReveal(
      order: 2,
      child: AdmPanel(
        divided: true,
        children: [
          for (final s in page.items.take(3))
            AdmRow(
              leading: AdmAvatar(s.name, size: 40),
              title: s.name,
              subtitle: s.campus,
              onTap: () => unawaited(open(StudentDetailScreen(id: s.id))),
            ),
          if (counts.pending > 3)
            TextButton(
              onPressed: () =>
                  unawaited(open(const StudentsScreen(initialTab: 'pending'))),
              child: Text('See all ${counts.pending}'),
            ),
        ],
      ),
    ),
  ];
}

/// The website's admin dashboard for this role: today's numbers, then the
/// lists behind them.
class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.dash, required this.onRetry});
  final AsyncValue<StaffDashboard> dash;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final d = dash.value;
    if (d == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: dash.hasError
            ? StateMessage.error(
                asApiError(dash.error, 'Could not load the dashboard.'),
                onRetry: onRetry,
                compact: true,
              )
            : const AdmLoading(rows: 3),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdmHeading('Today'),
        Text(d.scopeTitle, style: AdmText.strong()),
        if (d.scopeNote.isNotEmpty)
          Text('Today: ${d.scopeNote}', style: AdmText.small()),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (i, c) in d.cards.indexed)
                  SizedBox(
                    width: w,
                    child: AdmReveal(order: i, child: _Figure(c)),
                  ),
              ],
            );
          },
        ),
        for (final l in d.lists) ..._list(l),
      ],
    );
  }

  List<Widget> _list(DashList l) => [
    AdmHeading(
      l.label,
      trailing: AdmBadge(
        '${l.total}',
        tone: l.alert && l.total > 0 ? AdmTone.bad : AdmTone.neutral,
      ),
    ),
    AdmPanel(
      divided: true,
      children: [
        if (l.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l.empty, style: AdmText.small()),
          ),
        for (final r in l.rows)
          AdmRow(
            leading: AdmAvatar(r.isEmpty ? '' : r.first, size: 38),
            title: r.isEmpty ? '' : r.first,
            subtitle: r
                .skip(1)
                .where((c) => c.isNotEmpty && c != '—')
                .join(' · '),
          ),
      ],
    ),
  ];
}

/// One number of the day.
class _Figure extends StatelessWidget {
  const _Figure(this.c);
  final StatCard c;

  static IconData _icon(String label) {
    final t = label.toLowerCase();
    if (t.contains('regist')) return Icons.how_to_reg_rounded;
    if (t.contains('student')) return Icons.groups_rounded;
    if (t.contains('contest')) return Icons.emoji_events_rounded;
    if (t.contains('submi') || t.contains('attempt')) {
      return Icons.task_alt_rounded;
    }
    if (t.contains('pay') || t.contains('revenue')) {
      return Icons.payments_rounded;
    }
    if (t.contains('certif')) return Icons.workspace_premium_rounded;
    return Icons.insights_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final change = [
      c.change,
      c.changeLabel,
    ].where((v) => v.isNotEmpty).join(' ');
    return MergeSemantics(
      child: AdmPanel(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              AdmIconTile(_icon(c.label), size: 36),
              const Spacer(),
              if (c.change.isNotEmpty)
                Icon(
                  c.down
                      ? Icons.trending_down_rounded
                      : Icons.trending_up_rounded,
                  size: 20,
                  color: c.down ? Adm.bad : Adm.ok,
                ),
            ],
          ),
          const SizedBox(height: 10),
          AdmCount(c.value, style: AdmText.figure()),
          Text(
            c.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AdmText.strong(),
          ),
          Text(
            change,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AdmText.small(c.down ? Adm.bad : Adm.muted),
          ),
        ],
      ),
    );
  }
}
