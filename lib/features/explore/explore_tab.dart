import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/pip_refresh.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../assessments/assessment_models.dart';
import '../assessments/assessments_screen.dart';
import '../blog/blog_data.dart';
import '../blog/blog_screens.dart';
import '../books/book_data.dart';
import '../books/book_screen.dart';
import '../books/books_screen.dart';
import '../cart/cart_screen.dart';
import '../cart/cart_state.dart';
import '../contests/data/contest_models.dart';
import '../contests/data/contest_repository.dart';
import '../contests/presentation/contest_detail_screen.dart';
import '../contests/presentation/contests_tab.dart';
import '../events/event_data.dart';
import '../events/event_detail_screen.dart';
import '../events/events_screen.dart';
import '../gallery/art_data.dart';
import '../gallery/artwork_screen.dart';
import '../gallery/gallery_screen.dart';
import '../home/data/dashboard.dart';
import 'poster.dart';

/// The first page of one Explore section. A section that is empty or cannot
/// be loaded (an older server) is simply not shown.
FutureProvider<List<T>> _section<T>(
  String path,
  String key,
  T Function(Map<String, dynamic>) parse,
) => FutureProvider.autoDispose<List<T>>((ref) async {
  final uri = Uri.parse(path);
  final r = await ref
      .watch(apiProvider)
      .get(uri.path, query: uri.queryParameters);
  return [for (final j in asMapList(r.data[key])) parse(j)];
}, retry: (_, _) => null);

final _eventsProvider = _section(
  '/events?when=upcoming&per_page=8',
  'events',
  EventCardData.fromJson,
);
final _assessmentsProvider = _section(
  '/assessments',
  'assessments',
  AssessmentItem.fromJson,
);
final _artProvider = _section('/gallery', 'entries', ArtCard.fromJson);
final _booksProvider = _section('/books', 'books', BookCard.fromJson);
final _blogProvider = _section('/blog', 'articles', ArticleCard.fromJson);

/// Discovery page: contests first, then everything else as rows.
class ExploreTab extends ConsumerWidget {
  const ExploreTab({super.key});

  Future<void> _push(BuildContext context, WidgetRef ref, Widget page) async {
    await Navigator.of(context).push(FadeUpRoute(builder: (_) => page));
    if (context.mounted) ref.invalidate(cartInfoProvider);
  }

  Future<void> _refresh(WidgetRef ref) async {
    for (final p in [
      _eventsProvider,
      _assessmentsProvider,
      _artProvider,
      _booksProvider,
      _blogProvider,
    ]) {
      ref.invalidate(p);
    }
    ref.invalidate(cartInfoProvider);
    await ref.read(dashboardProvider.notifier).refresh();
  }

  void _openContest(BuildContext context, WidgetRef ref, ContestSummary c) =>
      _push(context, ref, ContestDetailScreen(summary: c));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    var contests = dash.data?.matched ?? const <ContestSummary>[];
    var heading = contests.isNotEmpty && contests.every((c) => c.registered)
        ? 'Your contests'
        : 'Contests for you';
    // Nothing matched: show the newest contests instead of an empty top.
    if (contests.isEmpty && !(dash.data == null && dash.error == null)) {
      contests = ref.watch(contestListProvider).items;
      heading = 'Latest contests';
    }
    final hero = contests.isEmpty
        ? null
        : contests.firstWhere(
            (c) => !c.registered,
            orElse: () => contests.first,
          );
    final rest = [
      for (final c in contests)
        if (!identical(c, hero)) c,
    ].take(3).toList();
    // Staff read about contests and events; only students take part and buy.
    final student = ref.watch(isStudentProvider);
    final cart = ref.watch(cartInfoProvider).value?.count ?? 0;
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      1.8,
    );

    final events = (ref.watch(_eventsProvider).value ?? const []).take(6);
    final assessments = student
        ? (ref.watch(_assessmentsProvider).value ?? const [])
        : const <AssessmentItem>[];
    final art = (ref.watch(_artProvider).value ?? const []).take(8).toList();
    final books = (ref.watch(_booksProvider).value ?? const [])
        .take(8)
        .toList();
    final articles = (ref.watch(_blogProvider).value ?? const [])
        .take(2)
        .toList();

    Widget heading0(String title, String link, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 8, 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: PtgText.display(22, weight: 700))),
          TextButton(
            onPressed: onTap,
            child: Text(
              link,
              semanticsLabel: '$link $title',
              style: PtgText.body(14, weight: 900, color: Ptg.tealDark),
            ),
          ),
        ],
      ),
    );

    Widget rail(double height, List<Widget> children) => SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => children[i],
      ),
    );

    return SafeArea(
      bottom: false,
      child: PipRefresh(
        loadingText: 'Looking for something new…',
        failed: () => ref.read(dashboardProvider).error != null,
        onRefresh: () => _refresh(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Explore',
                      style: PtgText.display(32, weight: 700),
                    ),
                  ),
                  if (student)
                    Badge(
                      isLabelVisible: cart > 0,
                      label: Text('$cart'),
                      backgroundColor: Ptg.orange,
                      textColor: Ptg.navy,
                      child: IconButton(
                        tooltip: 'Cart',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: Ptg.line, width: 1.5),
                          fixedSize: const Size(48, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(
                          Icons.shopping_cart_outlined,
                          color: Ptg.navy,
                        ),
                        onPressed: () =>
                            _push(context, ref, const CartScreen()),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Pressable(
                onTap: () =>
                    _push(context, ref, const AllContestsScreen(search: true)),
                scale: .98,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Ptg.line, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, color: Ptg.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Search contests',
                          style: PtgText.body(15.5, color: Ptg.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hero != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: _Hero(
                  contest: hero,
                  onTap: () => _openContest(context, ref, hero),
                ),
              )
            else if (dash.data == null && dash.error == null)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Shimmer(child: Skel(h: 220, r: 28)),
              ),
            heading0(
              rest.isEmpty ? 'Contests' : heading,
              'All contests',
              () => _push(context, ref, const AllContestsScreen()),
            ),
            for (final c in rest)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: _ContestRow(
                  contest: c,
                  onTap: () => _openContest(context, ref, c),
                ),
              ),
            if (events.isNotEmpty) ...[
              heading0(
                'Events',
                'More',
                () => _push(context, ref, const EventsScreen()),
              ),
              rail(150 * scale, [
                for (final e in events)
                  _EventCard(
                    event: e,
                    onTap: () =>
                        _push(context, ref, EventDetailScreen(uuid: e.uuid)),
                  ),
              ]),
            ],
            if (assessments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: _Practice(
                  count: assessments.length,
                  onTap: () => _push(context, ref, const AssessmentsScreen()),
                ),
              ),
            if (art.isNotEmpty) ...[
              heading0(
                'Art by students',
                'More',
                () => _push(context, ref, const GalleryScreen()),
              ),
              rail(230 + 44 * scale, [
                for (final a in art)
                  _Tile(
                    width: 180,
                    height: 230,
                    radius: 24,
                    title: a.title.isEmpty ? 'Artwork' : a.title,
                    image: a.imageUrl,
                    caption: 'by ${a.student}',
                    onTap: () =>
                        _push(context, ref, ArtworkScreen(uuid: a.uuid)),
                  ),
              ]),
            ],
            if (books.isNotEmpty) ...[
              heading0(
                'Books',
                'More',
                () => _push(context, ref, const BooksScreen()),
              ),
              rail(160 + 26 * scale, [
                for (final b in books)
                  _Tile(
                    width: 112,
                    height: 156,
                    radius: 12,
                    title: b.title.isEmpty ? 'Book' : b.title,
                    image: b.cover,
                    printTitle: true,
                    caption: b.feeLabel,
                    onTap: () => _push(context, ref, BookScreen(slug: b.slug)),
                  ),
              ]),
            ],
            if (articles.isNotEmpty) ...[
              heading0(
                'Educator Speaks',
                'More',
                () => _push(context, ref, const BlogScreen()),
              ),
              for (final a in articles)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: _Row(
                    image: a.thumb,
                    title: a.title,
                    subtitle: a.author ?? '',
                    onTap: () =>
                        _push(context, ref, ArticleScreen(slug: a.slug)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.contest, required this.onTap});
  final ContestSummary contest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = contest;
    final when = c.registerBy;
    final label = c.registered ? 'Open' : (c.actionLabel ?? 'View');
    return Pressable(
      onTap: onTap,
      scale: .98,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Container(
          color: Ptg.navy,
          child: Stack(
            children: [
              Positioned(
                right: -50,
                top: -50,
                child: _circle(200, Ptg.navySoft),
              ),
              Positioned(right: -12, top: -12, child: _circle(124, Ptg.teal)),
              Positioned(right: 20, top: 20, child: _circle(60, Ptg.orange)),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (c.registered || when != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Ptg.orange,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          c.registered ? "You're registered" : when!,
                          style: PtgText.body(12, weight: 900),
                        ),
                      ),
                    const SizedBox(height: 56),
                    Text(
                      c.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: PtgText.display(
                        24,
                        weight: 700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        c.typeLabel ?? c.type,
                        c.feeLabel,
                      ].whereType<String>().join(' · '),
                      style: PtgText.body(
                        13.5,
                        color: const Color(0xFFC9D2EC),
                        weight: 800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: 170,
                      child: ChunkyButton(
                        label: label,
                        height: 46,
                        onPressed: onTap,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _ContestRow extends StatelessWidget {
  const _ContestRow({required this.contest, required this.onTap});
  final ContestSummary contest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Row(
    image: contest.imageUrl,
    title: contest.name,
    subtitle: [
      contest.typeLabel ?? contest.type,
      contest.registered ? 'Registered' : contest.registerBy,
    ].whereType<String>().join(' · '),
    onTap: onTap,
  );
}

/// Picture, two lines and a chevron.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.image,
  });
  final String? image;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    scale: .98,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Ptg.line, width: 1.5),
      ),
      child: Row(
        children: [
          Poster(title: title, url: image, width: 72, height: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(15, weight: 900),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Ptg.muted),
        ],
      ),
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onTap});
  final EventCardData event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (ground, _, _) = Poster.colorsFor(event.title);
    final dark = ground == Ptg.navy;
    final ink = dark ? Colors.white : Ptg.navy;
    final start = event.startsAt;
    return Pressable(
      onTap: onTap,
      scale: .97,
      child: Container(
        width: 232,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ground,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              start == null
                  ? 'Soon'
                  : DateFormat('dd MMM').format(start).toUpperCase(),
              style: PtgText.display(26, weight: 700, color: ink),
            ),
            const Spacer(),
            Text(
              event.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PtgText.display(17, weight: 700, color: ink),
            ),
            Text(
              '${event.placeLabel} · ${event.feeLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PtgText.body(12.5, weight: 800, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _Practice extends StatelessWidget {
  const _Practice({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    scale: .98,
    child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Ptg.tintNavy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white,
            child: Icon(Icons.fact_check_rounded, color: Ptg.teal, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Test yourself', style: PtgText.display(18, weight: 700)),
                Text(
                  '$count assessment${count == 1 ? '' : 's'} for your class',
                  style: PtgText.body(13, weight: 800),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_rounded, color: Ptg.navy),
        ],
      ),
    ),
  );
}

/// A tall picture with a caption, used for art and books.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.width,
    required this.height,
    required this.radius,
    required this.title,
    required this.caption,
    required this.onTap,
    this.image,
    this.printTitle = false,
  });
  final double width;
  final double height;
  final double radius;
  final String title;
  final String caption;
  final VoidCallback onTap;
  final String? image;

  /// Books without a cover get their title printed on the drawn one.
  final bool printTitle;

  @override
  Widget build(BuildContext context) {
    final (ground, _, _) = Poster.colorsFor(title);
    return Semantics(
      button: true,
      label: '$title, $caption',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: .97,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  Poster(
                    title: title,
                    url: image,
                    width: width,
                    height: height,
                    radius: radius,
                    book: printTitle,
                  ),
                  if (printTitle && image == null)
                    Positioned(
                      left: 12,
                      right: 8,
                      top: 14,
                      child: Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: PtgText.display(
                          15,
                          weight: 700,
                          color: ground == Ptg.navy ? Colors.white : Ptg.navy,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PtgText.body(12.5, weight: 850),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
