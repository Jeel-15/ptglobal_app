import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pip.dart';
import '../../../core/pip_refresh.dart';
import '../../../core/theme.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../../home/data/dashboard.dart';
import 'contest_card.dart';
import 'contest_detail_screen.dart';
import 'journey_card.dart';

/// "My contests" (web: my/profile/contests): registrations with level
/// progress, then open contests matched to the student's profile.
class MyContestsTab extends ConsumerWidget {
  const MyContestsTab({super.key, required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(dashboardProvider);
    final n = ref.read(dashboardProvider.notifier);
    final d = s.data;
    Widget body;
    if (d == null && s.loading) {
      body = Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: const [
            Skel(h: 190, r: 24),
            SizedBox(height: 14),
            Skel(h: 190, r: 24),
          ],
        ),
      );
    } else if (d == null) {
      body = StateMessage.error(s.error!, onRetry: n.refresh);
    } else {
      final matched = d.matched.where((c) => !c.registered).toList();
      body = PipRefresh(
        loadingText: 'Updating your progress…',
        failed: () => ref.read(dashboardProvider).error != null,
        onRefresh: n.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            if (s.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: StaleBanner(
                  text: 'Showing saved data',
                  onRetry: n.refresh,
                ),
              ),
            if (d.journeys.isEmpty)
              _Empty(onBrowse: onBrowse)
            else
              for (final j in d.journeys) ...[
                JourneyCard(j: j, full: true),
                const SizedBox(height: 14),
              ],
            if (matched.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Matched to your profile',
                style: PtgText.display(21, weight: 700),
              ),
              const SizedBox(height: 4),
              Text(
                'Open contests that fit your campus or class.',
                style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
              ),
              const SizedBox(height: 12),
              for (final c in matched) ...[
                ContestCard(
                  c: c,
                  onTap: () => Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => ContestDetailScreen(summary: c),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],
          ],
        ),
      );
    }
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text('My contests', style: PtgText.display(30, weight: 700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Your registrations and level progress.',
              style: PtgText.body(14.5, color: Ptg.muted, weight: 700),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      children: [
        const StateMessage(
          title: 'No registrations yet',
          body: 'Register for a contest to track your levels here.',
          mood: PipMood.shy,
          compact: true,
        ),
        SizedBox(
          width: 220,
          child: ChunkyButton(
            label: 'Find contests',
            height: 50,
            onPressed: onBrowse,
          ),
        ),
      ],
    ),
  );
}
