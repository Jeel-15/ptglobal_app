part of 'contest_detail_screen.dart';

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  _TabsDelegate({
    required this.tabs,
    required this.current,
    required this.onPick,
  });
  final List<_Tab> tabs;
  final _Tab current;
  final void Function(_Tab) onPick;

  static const _labels = {
    _Tab.overview: ('Overview', Icons.info_rounded),
    _Tab.levels: ('Levels', Icons.stairs_rounded),
    _Tab.results: ('Results', Icons.leaderboard_rounded),
    _Tab.awards: ('Awards', Icons.workspace_premium_rounded),
    _Tab.faq: ('FAQ', Icons.help_rounded),
  };

  @override
  double get minExtent => 60;
  @override
  double get maxExtent => 60;

  @override
  Widget build(BuildContext context, double shrink, bool overlaps) => Container(
    color: Ptg.cream,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      itemCount: tabs.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final t = tabs[i];
        final on = t == current;
        return Pressable(
          onTap: () => onPick(t),
          child: AnimatedContainer(
            duration: Ptg.base,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? Ptg.navy : Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? Ptg.navy : Ptg.line, width: 1.5),
            ),
            child: Row(
              children: [
                Icon(
                  _labels[t]!.$2,
                  size: 16,
                  color: on ? Colors.white : Ptg.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  _labels[t]!.$1,
                  style: PtgText.body(
                    13.5,
                    weight: 850,
                    color: on ? Colors.white : Ptg.navy,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  bool shouldRebuild(covariant _TabsDelegate old) =>
      old.current != current || old.tabs.length != tabs.length;
}

// ------------------------------------------------------------- tab bodies

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.detail, required this.extras});
  final ContestDetail detail;
  final ContestExtras extras;

  @override
  Widget build(BuildContext context) {
    final c = detail.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if ((extras.video != null)) ...[
          _VideoCard(id: extras.video!.youtubeId, poster: extras.video?.poster),
          const SizedBox(height: 18),
        ],
        if (detail.description.isNotEmpty)
          _Card(
            title: 'About this contest',
            icon: Icons.menu_book_rounded,
            child: ExpandableBlock(child: HtmlLite(detail.description)),
          ),
        if (detail.keyDates.isNotEmpty)
          _Card(
            title: 'Key dates',
            icon: Icons.event_rounded,
            child: _Timeline(dates: detail.keyDates, embedded: true),
          ),
        if ((detail.instructions ?? '').isNotEmpty)
          _Card(
            title: 'Instructions',
            icon: Icons.checklist_rounded,
            tone: Ptg.tintOrange,
            child: HtmlLite(detail.instructions!),
          ),
        for (final s in extras.infoSections)
          _Card(
            title: s.heading,
            icon: Icons.article_rounded,
            iconUrl: s.iconUrl,
            child: _SectionBody(s),
          ),
        if (extras.partners.isNotEmpty)
          _Card(
            title: 'Partners',
            icon: Icons.handshake_rounded,
            child: Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [for (final p in extras.partners) _Partner(p)],
            ),
          ),
        if (detail.isUpload && c.registered && c.uuid != null) ...[
          SubmissionPanel(contestUuid: c.uuid!),
          const SizedBox(height: 14),
        ],
        _Downloads(detail: detail),
      ],
    );
  }
}

class _LevelsTab extends ConsumerWidget {
  const _LevelsTab({required this.detail});
  final ContestDetail detail;

  /// Why a level is locked; only the dashboard journey carries the reason.
  String? _lockNote(WidgetRef ref, int levelId) {
    final journeys = ref.watch(dashboardProvider).data?.journeys ?? const [];
    for (final j in journeys) {
      if (j.slug != detail.summary.slug) continue;
      for (final l in j.levels) {
        if (l.levelId == levelId && l.locked) return l.lockReason;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in detail.levels)
        LevelCard(
          l: l,
          note: _lockNote(ref, l.id),
          onOpenResult: () => Navigator.of(context).push(
            FadeUpRoute(
              builder: (_) => ResultScreen(
                contestUuid: detail.summary.uuid ?? '',
                attemptUuid: l.attemptUuid ?? '',
                levelName: l.name,
              ),
            ),
          ),
        ),
      if (detail.categoryOptions.isNotEmpty)
        _Card(
          title: 'Categories',
          icon: Icons.category_rounded,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in detail.categoryOptions)
                Chip2(k.$2, bg: Ptg.tintTeal, fg: Ptg.tealDark),
            ],
          ),
        ),
    ],
  );
}

class _ResultsTab extends StatelessWidget {
  const _ResultsTab({required this.detail});
  final ContestDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = detail.summary;
    final ex = detail.extras;
    final extra = <Widget>[
      if (ex.gallery.isNotEmpty)
        _Card(
          title: 'Winning artwork',
          icon: Icons.palette_rounded,
          child: GalleryGrid(cards: ex.gallery),
        ),
      if (ex.ceremony != null) CeremonyCard(c: ex.ceremony!),
    ];
    if (!detail.resultsPublished) {
      return Column(
        children: [
          _Card(
            title: 'Results',
            icon: Icons.hourglass_top_rounded,
            tone: Ptg.tintTeal,
            child: Text(
              detail.resultDate != null
                  ? 'Results will be published on ${prettyDate(detail.resultDate)}. Leaderboard and winners appear here once they are out.'
                  : 'Results are published after the contest ends. Leaderboard and winners appear here.',
              style: PtgText.body(15, weight: 700, color: Ptg.tealDark),
            ),
          ),
          ...extra,
        ],
      );
    }
    return Column(
      children: [
        _Card(
          title: 'Results are out',
          icon: Icons.emoji_events_rounded,
          tone: Ptg.tintOrange,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                child: ChunkyButton(
                  label: 'Leaderboard',
                  height: 48,
                  onPressed: () => Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) =>
                          LeaderboardScreen(contestUuid: c.uuid ?? ''),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                child: ChunkyButton.secondary(
                  label: 'Winners',
                  height: 48,
                  onPressed: () => Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => WinnersScreen(contestUuid: c.uuid ?? ''),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AwardsTab extends StatelessWidget {
  const _AwardsTab({required this.detail, required this.extras});
  final ContestDetail detail;
  final ContestExtras extras;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (detail.awardDate != null)
        _Card(
          title: 'Award date',
          icon: Icons.workspace_premium_rounded,
          tone: Ptg.tintOrange,
          child: Text(
            detail.awardDate!,
            style: PtgText.body(16, weight: 800, color: Ptg.orangeDark),
          ),
        ),
      for (final s in extras.awardSections)
        _Card(
          title: s.heading,
          icon: Icons.stars_rounded,
          iconUrl: s.iconUrl,
          child: _SectionBody(s),
        ),
      if (extras.awardSections.isEmpty && detail.awardDate == null)
        Text(
          'Awards will be announced here.',
          style: PtgText.body(15, color: Ptg.muted),
        ),
    ],
  );
}

class _FaqTab extends StatefulWidget {
  const _FaqTab({required this.faqs});
  final List<FaqItem> faqs;

  @override
  State<_FaqTab> createState() => _FaqTabState();
}

class _FaqTabState extends State<_FaqTab> {
  int _open = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < widget.faqs.length; i++)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _open == i ? Ptg.teal : Ptg.line,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() => _open = _open == i ? -1 : i),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.faqs[i].q,
                          style: PtgText.body(15, weight: 850),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open == i ? .5 : 0,
                        duration: Ptg.base,
                        child: const Icon(
                          Icons.expand_more_rounded,
                          color: Ptg.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: Ptg.base,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _open == i
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            widget.faqs[i].a,
                            style: PtgText.body(
                              14.5,
                              color: Ptg.muted,
                              height: 1.55,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
    ],
  );
}

// ---------------------------------------------------------------- pieces

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.icon,
    required this.child,
    this.tone,
    this.iconUrl,
  });
  final String title;
  final IconData icon;
  final String? iconUrl;
  final Widget child;
  final Color? tone;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: tone ?? Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: tone == null ? Border.all(color: Ptg.line, width: 1.5) : null,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              padding: iconUrl != null ? const EdgeInsets.all(5) : null,
              decoration: BoxDecoration(
                color: tone == null ? Ptg.tintTeal : Colors.white,
                borderRadius: BorderRadius.circular(11),
              ),
              child: iconUrl != null
                  ? NetImage(
                      iconUrl,
                      fit: BoxFit.contain,
                      fallback: Icon(icon, size: 18, color: Ptg.tealDark),
                    )
                  : Icon(icon, size: 18, color: Ptg.tealDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title, style: PtgText.display(18, weight: 700)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _SectionBody extends StatelessWidget {
  const _SectionBody(this.s);
  final PageSection s;

  @override
  Widget build(BuildContext context) {
    if (!s.isTable) return HtmlLite(s.bodyHtml ?? '');
    // Table -> stacked rows: first column is the label, the rest are values.
    return Column(
      children: [
        for (final r in s.rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Ptg.cream,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    r.isNotEmpty ? r.first : '',
                    style: PtgText.body(14.5, weight: 850),
                  ),
                ),
                for (var i = 1; i < r.length; i++)
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        r[i],
                        style: PtgText.body(
                          14,
                          weight: 700,
                          color: Ptg.tealDark,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
