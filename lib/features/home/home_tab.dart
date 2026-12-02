import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pip.dart';
import '../../core/providers.dart';
import '../../core/pip_refresh.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/widgets.dart';
import '../contests/presentation/contest_card.dart';
import '../contests/presentation/contest_detail_screen.dart';
import '../contests/data/contest_models.dart';
import '../contests/presentation/journey_card.dart';
import 'data/dashboard.dart';

IconData _icon(String name) => switch (name) {
  'emoji_events' => Icons.emoji_events_rounded,
  'quiz' => Icons.quiz_rounded,
  'verified' => Icons.verified_rounded,
  'workspace_premium' => Icons.workspace_premium_rounded,
  'person_edit' => Icons.person_rounded,
  'play_circle' => Icons.play_circle_rounded,
  'flag' => Icons.flag_rounded,
  'bolt' => Icons.bolt_rounded,
  _ => Icons.auto_awesome_rounded,
};

/// Home (S2 dashboard). Cached copy paints instantly, then refreshes.
class HomeTab extends ConsumerWidget {
  const HomeTab({
    super.key,
    required this.onOpenContests,
    required this.onOpenMine,
    required this.onOpenProfile,
  });
  final VoidCallback onOpenContests;
  final VoidCallback onOpenMine;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final s = ref.watch(dashboardProvider);
    final n = ref.read(dashboardProvider.notifier);
    final d = s.data;

    Widget body;
    if (d == null && s.loading) {
      body = const _HomeSkeleton();
    } else if (d == null) {
      body = StateMessage.error(s.error!, onRetry: n.refresh);
    } else {
      body = _Content(
        d: d,
        stale: s.error != null,
        onRetry: n.refresh,
        onOpenContests: onOpenContests,
        onOpenMine: onOpenMine,
        onOpenProfile: onOpenProfile,
      );
    }
    return SafeArea(
      bottom: false,
      child: PipRefresh(
        loadingText: 'Checking your contests…',
        failed: () => ref.read(dashboardProvider).error != null,
        onRefresh: n.refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                name: user?.firstName ?? 'there',
                avatar: d?.avatarUrl ?? user?.avatarUrl,
                initials: user?.initials ?? '?',
                campus: d?.campusLine,
                best: d?.bestPercent,
              ),
            ),
            if (d != null && s.error == null || d == null)
              const SliverToBoxAdapter(child: SizedBox())
            else
              SliverToBoxAdapter(
                child: StaleBanner(
                  text: 'Showing saved data',
                  onRetry: n.refresh,
                ),
              ),
            SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 360),
                child: AnimatedSwitcher(duration: Ptg.base, child: body),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatefulWidget {
  const _Header({
    required this.name,
    this.avatar,
    this.initials = '?',
    this.campus,
    this.best,
  });
  final String name;
  final String? avatar;
  final String initials;
  final String? campus;
  final int? best;
  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  final _pip = PipController()..mood = PipMood.hello;

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  String get _greet {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
    child: Row(
      children: [
        ClipOval(
          child: SizedBox(
            width: 56,
            height: 56,
            child: NetImage(
              widget.avatar,
              fallback: Container(
                color: Ptg.tintTeal,
                alignment: Alignment.center,
                child: Text(
                  widget.initials,
                  style: PtgText.display(20, color: Ptg.tealDark),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greet,
                style: PtgText.body(15, color: Ptg.muted, weight: 800),
              ),
              Text(
                '${widget.name}!',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PtgText.display(28, weight: 700),
              ),
              if (widget.campus != null)
                Text(
                  widget.campus!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                ),
            ],
          ),
        ),
        GestureDetector(
          onTap: () {
            _pip.hop();
            _pip.mood = PipMood.cheer;
            Haptics.tap();
          },
          child: Column(
            children: [
              SizedBox(
                width: 64,
                height: 66,
                child: Pip(controller: _pip, size: 64),
              ),
              if (widget.best != null)
                Text(
                  'Best ${widget.best}%',
                  style: PtgText.body(11.5, weight: 800, color: Ptg.tealDark),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Content extends StatelessWidget {
  const _Content({
    required this.d,
    required this.stale,
    required this.onRetry,
    required this.onOpenContests,
    required this.onOpenMine,
    required this.onOpenProfile,
  });
  final Dashboard d;
  final bool stale;
  final VoidCallback onRetry;
  final VoidCallback onOpenContests;
  final VoidCallback onOpenMine;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('content'),
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (d.stats.isNotEmpty) _Stats(stats: d.stats),
          for (final a in d.actions) ...[
            const SizedBox(height: 16),
            _ActionCard(
              a: a,
              onTap: () {
                if (a.key == 'profile') {
                  onOpenProfile();
                  return;
                }
                final slug = Uri.tryParse(a.url ?? '')?.pathSegments;
                if (slug != null &&
                    slug.length >= 2 &&
                    slug[slug.length - 2] == 'contests') {
                  Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => ContestDetailScreen(
                        summary: ContestSummary(
                          id: 0,
                          slug: slug.last,
                          name: a.title,
                        ),
                      ),
                    ),
                  );
                } else {
                  onOpenMine();
                }
              },
            ),
          ],
          if (d.completionPercent < 100) ...[
            const SizedBox(height: 16),
            _Completion(d: d, onTap: onOpenProfile),
          ],
          if (d.journeys.isNotEmpty) ...[
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Continue contests',
                    style: PtgText.display(22, weight: 700),
                  ),
                ),
                GestureDetector(
                  onTap: onOpenMine,
                  child: Text(
                    'See all',
                    style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final j in d.journeys.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: JourneyCard(j: j),
              ),
          ],
          const SizedBox(height: 26),
          Text('Recent scores', style: PtgText.display(22, weight: 700)),
          const SizedBox(height: 12),
          _Scores(scores: d.scores),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Open for you',
                  style: PtgText.display(22, weight: 700),
                ),
              ),
              GestureDetector(
                onTap: onOpenContests,
                child: Text(
                  'See all',
                  style: PtgText.body(14, weight: 800, color: Ptg.tealDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (d.upcoming.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Ptg.line, width: 1.5),
              ),
              child: Text(
                'No open contests match your profile right now. Check back soon!',
                style: PtgText.body(15, color: Ptg.muted),
              ),
            )
          else
            for (final c in d.upcoming)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: ContestCard(
                  c: c,
                  onTap: () => Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => ContestDetailScreen(summary: c),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// The website's "Recent scores" bars.
class _Scores extends StatelessWidget {
  const _Scores({required this.scores});
  final List<ScoreBar> scores;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: scores.isEmpty
        ? Text(
            'Submit a quiz level to see scores here.',
            style: PtgText.body(15, color: Ptg.muted),
          )
        : Column(
            children: [
              for (var i = 0; i < scores.length; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                _row(scores[i]),
              ],
            ],
          ),
  );

  Widget _row(ScoreBar s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            s.passed
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: s.passed ? Ptg.tealDark : Ptg.muted,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(s.label, style: PtgText.body(14, weight: 800))),
          const SizedBox(width: 8),
          Text('${s.percent}%', style: PtgText.body(14.5, weight: 850)),
        ],
      ),
      const SizedBox(height: 7),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: s.percent / 100,
          minHeight: 8,
          backgroundColor: Ptg.tintNavy,
          color: s.passed ? Ptg.teal : Ptg.orange,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        [
          ?s.when,
          s.published ? 'Results published' : 'Your score (results pending)',
        ].join(' · '),
        style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
      ),
    ],
  );
}

class _Stats extends StatelessWidget {
  const _Stats({required this.stats});
  final List<DashStat> stats;

  @override
  Widget build(BuildContext context) {
    const colors = [Ptg.teal, Ptg.orange, Color(0xFF6C5CE7), Color(0xFFE5484D)];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      // Taller tiles for large system fonts.
      childAspectRatio:
          2.1 /
          (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.7),
      children: [
        for (var i = 0; i < stats.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Ptg.line, width: 1.5),
              boxShadow: const [
                BoxShadow(color: Ptg.line, offset: Offset(0, 3)),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors[i % colors.length].withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _icon(stats[i].icon),
                    color: colors[i % colors.length],
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: stats[i].value.toDouble()),
                        duration: Ptg.emphasis,
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => Text(
                          '${v.round()}',
                          style: PtgText.display(22, weight: 700, height: 1),
                        ),
                      ),
                      Text(
                        stats[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PtgText.body(
                          12.5,
                          color: Ptg.muted,
                          weight: 800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.a, required this.onTap});
  final NextAction a;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final orange = a.tone == 'orange';
    final bg = orange ? Ptg.tintOrange : Ptg.tintTeal;
    final fg = orange ? Ptg.orangeDark : Ptg.tealDark;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Icon(
              _icon(a.icon.isEmpty ? 'person_edit' : a.icon),
              color: fg,
              size: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.title, style: PtgText.display(17, weight: 650)),
                  const SizedBox(height: 2),
                  Text(
                    a.detail,
                    style: PtgText.body(13.5, color: fg, weight: 700),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: fg),
          ],
        ),
      ),
    );
  }
}

class _Completion extends StatelessWidget {
  const _Completion({required this.d, required this.onTap});
  final Dashboard d;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Ptg.line, width: 1.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: d.completionPercent / 100),
                  duration: Ptg.emphasis,
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(
                    value: v,
                    strokeWidth: 6,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Ptg.tintNavy,
                    color: Ptg.teal,
                  ),
                ),
                Text(
                  '${d.completionPercent}%',
                  style: PtgText.body(13, weight: 800),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile ${d.completionLabel.toLowerCase()}',
                  style: PtgText.display(17, weight: 650),
                ),
                Text(
                  d.missing.isEmpty
                      ? 'Looking good'
                      : 'Add ${d.missing.join(', ')}',
                  style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) => const Shimmer(
    child: Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, 28),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Skel(h: 66, r: 20)),
              SizedBox(width: 12),
              Expanded(child: Skel(h: 66, r: 20)),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Skel(h: 66, r: 20)),
              SizedBox(width: 12),
              Expanded(child: Skel(h: 66, r: 20)),
            ],
          ),
          SizedBox(height: 16),
          Skel(h: 78, r: 22),
          SizedBox(height: 26),
          ContestCardSkeleton(),
        ],
      ),
    ),
  );
}
