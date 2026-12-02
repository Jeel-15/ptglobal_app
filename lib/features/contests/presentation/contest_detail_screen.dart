import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../cart/cart_screen.dart';
import '../../cart/cart_state.dart';
import '../../../core/files.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/feedback.dart';
import '../../../core/theme.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../data/contest_models.dart';
import '../data/contest_repository.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../data/contest_extras.dart';
import '../../../core/util/dates.dart';
import 'contest_blocks.dart';
import 'contest_card.dart';
import 'registration_flow.dart';
import '../../home/data/dashboard.dart';
import '../../quiz/quiz_player_screen.dart';
import '../../results/results_screens.dart';
import '../../submissions/submission_panel.dart';

part 'contest_detail_hero.dart';
part 'contest_detail_tabs.dart';
part 'contest_detail_extras.dart';
part 'contest_detail_cta.dart';

/// Contest detail (S3 read side). Registration/payment (S4) comes next; the
/// CTA reflects real state from the API but does not submit yet.
class ContestDetailScreen extends ConsumerStatefulWidget {
  const ContestDetailScreen({super.key, required this.summary});
  final ContestSummary summary;

  @override
  ConsumerState<ContestDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<ContestDetailScreen> {
  late Future<String> _uuid = ref
      .read(contestRepoProvider)
      .resolveUuid(widget.summary);

  void _retry() => setState(() {
    _uuid = ref.read(contestRepoProvider).resolveUuid(widget.summary);
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Ptg.cream,
        body: FutureBuilder<String>(
          future: _uuid,
          builder: (context, snap) {
            if (snap.hasError) {
              final e = snap.error;
              return _Frame(
                summary: widget.summary,
                child: StateMessage.error(
                  e is ApiException
                      ? e
                      : ApiException(kind: ApiErrorKind.unknown, message: '$e'),
                  onRetry: _retry,
                ),
              );
            }
            if (!snap.hasData) {
              return _Frame(summary: widget.summary, loading: true);
            }
            final d = ref.watch(contestDetailProvider(snap.data!));
            return d.when(
              loading: () => _Frame(summary: widget.summary, loading: true),
              error: (e, _) => _Frame(
                summary: widget.summary,
                child: StateMessage.error(
                  e is ApiException
                      ? e
                      : ApiException(kind: ApiErrorKind.unknown, message: '$e'),
                  onRetry: () =>
                      ref.invalidate(contestDetailProvider(snap.data!)),
                ),
              ),
              data: (detail) => _Loaded(detail: detail),
            );
          },
        ),
      ),
    );
  }
}

/// Header + back button shared by loading / error / loaded.
class _Frame extends StatelessWidget {
  const _Frame({required this.summary, this.child, this.loading = false});
  final ContestSummary summary;
  final Widget? child;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Hero(summary: summary, image: summary.imageUrl),
        Expanded(
          child: loading
              ? const Shimmer(
                  child: Padding(
                    padding: EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skel(h: 22),
                        SizedBox(height: 12),
                        Skel(w: 200, h: 22),
                        SizedBox(height: 26),
                        Skel(h: 90, r: 20),
                        SizedBox(height: 18),
                        Skel(h: 14),
                        SizedBox(height: 8),
                        Skel(h: 14),
                        SizedBox(height: 8),
                        Skel(w: 240, h: 14),
                      ],
                    ),
                  ),
                )
              : (child ?? const SizedBox()),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.summary, this.image});
  final ContestSummary summary;
  final String? image;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      height: 210 + top,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Ptg.navyDeep, Ptg.navy, Color(0xFF0D3552)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: StarField(count: 26)),
          Center(
            child: Padding(
              padding: EdgeInsets.only(top: top + 20),
              child: Hero(
                tag: 'contest-img-${summary.id}',
                child: Container(
                  width: 112,
                  height: 112,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 18),
                    ],
                  ),
                  child: NetImage(
                    image,
                    fit: BoxFit.contain,
                    fallback: const Icon(
                      Icons.emoji_events_rounded,
                      color: Ptg.teal,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: .16),
              ),
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _Loaded extends ConsumerStatefulWidget {
  const _Loaded({required this.detail});
  final ContestDetail detail;

  @override
  ConsumerState<_Loaded> createState() => _LoadedState();
}

enum _Tab { overview, levels, results, awards, faq }

class _LoadedState extends ConsumerState<_Loaded> {
  _Tab _tab = _Tab.overview;
  final _scroll = ScrollController();
  final _content = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A new tab starts at its top. Without this a shorter tab opens scrolled
  /// past its own content, showing only the related contests under it.
  void _pickTab(_Tab t, double top) {
    Haptics.tap();
    final sliver = _content.currentContext?.findRenderObject();
    setState(() => _tab = t);
    if (sliver is! RenderSliver || !_scroll.hasClients) return;
    // 60 is the height of the pinned tab row.
    final start =
        sliver.constraints.precedingScrollExtent - kToolbarHeight - top - 60;
    if (start >= 0 && _scroll.offset > start) _scroll.jumpTo(start);
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final extras = detail.extras;
    final tabs = <_Tab>[
      _Tab.overview,
      if (detail.levels.isNotEmpty || detail.categoryOptions.isNotEmpty)
        _Tab.levels,
      _Tab.results,
      if (extras.awardSections.isNotEmpty || detail.awardDate != null)
        _Tab.awards,
      if (extras.faqs.isNotEmpty) _Tab.faq,
    ];
    final tab = tabs.contains(_tab) ? _tab : _Tab.overview;
    final top = MediaQuery.paddingOf(context).top;
    final art = detail.hasDetailsBanner && detail.banner != null;
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverAppBar(
                systemOverlayStyle: SystemUiOverlayStyle.light,
                pinned: true,
                expandedHeight: art ? width / 3 - top : 270,
                backgroundColor: Ptg.navy,
                surfaceTintColor: Colors.transparent,
                leading: Padding(
                  padding: const EdgeInsets.all(6),
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: .35),
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: art
                      ? _ArtBanner(img: detail.banner!)
                      : _HeroBackdrop(
                          detail: detail,
                          extras: extras,
                          topPad: top,
                        ),
                ),
                title: null,
              ),
              if (art) SliverToBoxAdapter(child: _HeroInfo(detail: detail)),
              SliverToBoxAdapter(child: _Facts(detail: detail)),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabsDelegate(
                  tabs: tabs,
                  current: tab,
                  onPick: (t) => _pickTab(t, top),
                ),
              ),
              SliverPadding(
                key: _content,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                sliver: SliverToBoxAdapter(
                  child: AnimatedSwitcher(
                    duration: Ptg.base,
                    child: KeyedSubtree(
                      key: ValueKey(tab),
                      child: switch (tab) {
                        _Tab.overview => _OverviewTab(
                          detail: detail,
                          extras: extras,
                        ),
                        _Tab.levels => _LevelsTab(detail: detail),
                        _Tab.results => _ResultsTab(detail: detail),
                        _Tab.awards => _AwardsTab(
                          detail: detail,
                          extras: extras,
                        ),
                        _Tab.faq => _FaqTab(faqs: extras.faqs),
                      },
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: RelatedStrip(
                  title: 'Contests you may like',
                  items: extras.related,
                  onOpen: (c) => _openSide(context, c),
                ),
              ),
              SliverToBoxAdapter(
                child: RelatedStrip(
                  title: 'Featured',
                  items: extras.featured
                      .where(
                        (f) => !extras.related.any((r) => r.slug == f.slug),
                      )
                      .toList(),
                  onOpen: (c) => _openSide(context, c),
                ),
              ),
              SliverToBoxAdapter(child: DiscoverStrip(items: extras.discover)),
            ],
          ),
        ),
        _Cta(detail: detail),
      ],
    );
  }
}

String _statusLine(ContestDetail d) => d.summary.statusLabel ?? '';

/// Banner image (or brand gradient) with the title, chips and promo-video
/// play button laid over it.
