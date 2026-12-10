import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import 'fx/sound.dart';
import 'faces.dart';
import 'caption.dart';
import 'foot_row.dart';
import 'rooms/shelf_room.dart';
import 'wall/floating_wall.dart';
import 'wall/lightbox.dart';
import 'room.dart';
import 'stage/curved_stage.dart';
import 'stage/stage_math.dart';
import 'search/explore_search.dart';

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

/// Explore: one dark, full-screen stage with a room for each thing to find.
class ExploreTab extends ConsumerStatefulWidget {
  const ExploreTab({super.key});

  @override
  ConsumerState<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends ConsumerState<ExploreTab> {
  String? _room;
  bool _picked = false;
  List<RoomDef> _lastRooms = const [];
  WallLayout _wall = WallLayout.organic;
  int _dir = 1;
  PageController _pages = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(FadeUpRoute(builder: (_) => page));
    if (mounted) ref.invalidate(cartInfoProvider);
  }

  Future<void> _refresh() async {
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

  void _enter(RoomDef r) {
    final first = r.items.indexWhere((e) => e.badge == null);
    _i = r.id == 'contests' && first > 0 ? first : 0;
    _pages.dispose();
    _pages = PageController(initialPage: _i);
    _room = r.id;
  }

  void _pick(RoomDef r) {
    if (r.id == _room) return;
    _picked = true;
    ref.sfx(Sfx.swish);
    Haptics.tap();
    final rooms = _lastRooms;
    final from = rooms.indexWhere((e) => e.id == _room);
    final to = rooms.indexWhere((e) => e.id == r.id);
    setState(() {
      _dir = to >= from ? 1 : -1;
      _enter(r);
    });
  }

  void _go(int i, int count) {
    final to = i.clamp(0, count - 1);
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(
        to,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<RoomDef> _rooms({
    required List<ContestSummary> contests,
    required bool student,
  }) {
    final events = ref.watch(_eventsProvider).value ?? const [];
    final assessments = student
        ? (ref.watch(_assessmentsProvider).value ?? const <AssessmentItem>[])
        : const <AssessmentItem>[];
    final art = ref.watch(_artProvider).value ?? const [];
    final books = ref.watch(_booksProvider).value ?? const [];
    final articles = ref.watch(_blogProvider).value ?? const [];
    return [
      if (contests.isNotEmpty)
        RoomDef(
          id: 'contests',
          label: 'Contests',
          spec: StageSpec.cinematic,
          items: [
            for (final c in contests)
              ExploreItem(
                id: c.uuid ?? c.slug,
                title: c.name,
                meta: [
                  c.typeLabel ?? c.type,
                  c.feeLabel,
                  if (!c.registered && c.registerBy != null)
                    'Register by ${c.registerBy}',
                ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                image: c.imageUrl,
                badge: c.registered ? 'Registered' : null,
                cta: c.registered ? 'Open' : (c.actionLabel ?? 'View'),
                payload: c,
              ),
          ],
          onOpen: (e) =>
              _push(ContestDetailScreen(summary: e.payload! as ContestSummary)),
          onMore: () => _push(const AllContestsScreen()),
          moreLabel: 'All contests',
        ),
      if (events.isNotEmpty)
        RoomDef(
          id: 'events',
          label: 'Events',
          spec: StageSpec.panorama,
          face: Face.ticket,
          items: [
            for (final e in events.take(10))
              ExploreItem(
                id: e.uuid,
                title: e.title,
                meta: '${e.placeLabel} · ${e.feeLabel}',
                image: e.banner,
                date: e.startsAt,
                cta: 'View event',
                payload: e,
              ),
          ],
          onOpen: (e) => _push(EventDetailScreen(uuid: e.id)),
          onMore: () => _push(const EventsScreen()),
          moreLabel: 'All events',
        ),
      if (assessments.isNotEmpty)
        RoomDef(
          id: 'practice',
          label: 'Practice',
          spec: StageSpec.cinematic,
          items: [
            for (final a in assessments)
              ExploreItem(
                id: a.uuid,
                title: a.title,
                meta: [
                  '${a.questions} questions',
                  a.duration,
                ].where((s) => s.isNotEmpty).join(' · '),
                cta: 'Start',
              ),
          ],
          onOpen: (_) => _push(const AssessmentsScreen()),
          onMore: () => _push(const AssessmentsScreen()),
          moreLabel: 'All practice',
        ),
      if (art.isNotEmpty)
        RoomDef(
          id: 'art',
          label: 'Art',
          kind: RoomKind.wall,
          spec: StageSpec.portrait,
          items: [
            for (final a in art)
              ExploreItem(
                id: a.uuid,
                title: a.title.isEmpty ? 'Artwork' : a.title,
                meta: 'by ${a.student}',
                image: a.imageUrl,
                badge: a.isWinner ? 'Winner' : null,
                cta: 'See artwork',
              ),
          ],
          onOpen: (e) => _push(ArtworkScreen(uuid: e.id)),
          onMore: () => _push(const GalleryScreen()),
          moreLabel: 'Full gallery',
        ),
      if (books.isNotEmpty)
        RoomDef(
          id: 'books',
          label: 'Books',
          kind: RoomKind.shelf,
          spec: StageSpec.portrait,
          face: Face.book,
          items: [
            for (final b in books)
              ExploreItem(
                id: b.slug,
                title: b.title.isEmpty ? 'Book' : b.title,
                meta: b.feeLabel,
                image: b.cover,
                cta: 'Open book',
              ),
          ],
          onOpen: (e) => _push(BookScreen(slug: e.id)),
          onMore: () => _push(const BooksScreen()),
          moreLabel: 'All books',
        ),
      if (articles.isNotEmpty)
        RoomDef(
          id: 'reads',
          label: 'Reads',
          spec: StageSpec.panorama,
          face: Face.read,
          items: [
            for (final a in articles)
              ExploreItem(
                id: a.slug,
                title: a.title,
                meta: a.author ?? '',
                badge: 'Educator Speaks',
                image: a.thumb,
                cta: 'Read',
              ),
          ],
          onOpen: (e) => _push(ArticleScreen(slug: e.id)),
          onMore: () => _push(const BlogScreen()),
          moreLabel: 'All articles',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    var contests = dash.data?.matched ?? const <ContestSummary>[];
    // Nothing matched: show the newest contests instead of an empty room.
    if (contests.isEmpty && !(dash.data == null && dash.error == null)) {
      contests = ref.watch(contestListProvider).items;
    }
    contests = contests.take(10).toList();
    final student = ref.watch(isStudentProvider);
    final cart = ref.watch(cartInfoProvider).value?.count ?? 0;
    final sound = ref.watch(soundEnabledProvider);
    final rooms = _rooms(contests: contests, student: student);
    _lastRooms = rooms;
    // Until the person picks a room, follow the first one as rooms load in
    // (contests usually arrive after events).
    if (rooms.isNotEmpty &&
        (!rooms.any((r) => r.id == _room) ||
            (!_picked && rooms.first.id != _room))) {
      _enter(rooms.first);
    }
    final room = rooms.isEmpty
        ? null
        : rooms.firstWhere((r) => r.id == _room, orElse: () => rooms.first);
    final item = room == null || room.items.isEmpty
        ? null
        : room.items[_i.clamp(0, room.items.length - 1)];

    final loading = rooms.isEmpty && dash.data == null && dash.error == null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: Ptg.room,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Backdrop(
              title: item?.title ?? '',
              image: item?.image,
              plain:
                  room?.kind == RoomKind.wall || room?.kind == RoomKind.shelf,
            ),
            SafeArea(
              bottom: false,
              child: PipRefresh(
                loadingText: 'Looking for something new…',
                failed: () => ref.read(dashboardProvider).error != null,
                onRefresh: _refresh,
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    // On the wall, up/down drags belong to the wall, not to
                    // pull-to-refresh.
                    physics: room?.kind == RoomKind.wall
                        ? const NeverScrollableScrollPhysics()
                        : const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: box.maxHeight,
                      child: Column(
                        children: [
                          _TopBar(
                            sound: sound,
                            cart: cart,
                            student: student,
                            onSound: () {
                              final on = !sound;
                              ref.read(soundEnabledProvider.notifier).set(on);
                              Haptics.tap();
                              if (on) ref.sfx(Sfx.pop);
                            },
                            onSearch: () => _push(
                              ExploreSearchScreen(
                                entries: _searchEntries(
                                  contests: ref.read(contestListProvider).items,
                                  rooms: rooms,
                                ),
                              ),
                            ),
                            onCart: () => _push(const CartScreen()),
                          ),
                          if (rooms.length > 1)
                            _Switcher(
                              rooms: rooms,
                              current: room?.id,
                              onPick: _pick,
                            ),
                          if (loading)
                            const Expanded(
                              child: Padding(
                                padding: EdgeInsets.all(28),
                                child: Shimmer(child: Skel(h: 320, r: 28)),
                              ),
                            )
                          else if (room == null || item == null)
                            Expanded(
                              child: Center(
                                child: Text(
                                  'Nothing to explore yet.\nPull down to refresh.',
                                  textAlign: TextAlign.center,
                                  style: PtgText.body(
                                    15,
                                    weight: 800,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            )
                          else
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 380),
                                transitionBuilder: (c, a) => FadeTransition(
                                  opacity: a,
                                  child: SlideTransition(
                                    position:
                                        Tween(
                                          begin: Offset(.12 * _dir, 0),
                                          end: Offset.zero,
                                        ).animate(
                                          CurvedAnimation(
                                            parent: a,
                                            curve: Curves.easeOutCubic,
                                          ),
                                        ),
                                    child: c,
                                  ),
                                ),
                                child: KeyedSubtree(
                                  key: ValueKey(room.id),
                                  child: _body(room, item),
                                ),
                              ),
                            ),
                          SizedBox(
                            height: MediaQuery.paddingOf(context).bottom + 6,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(RoomDef room, ExploreItem item) {
    switch (room.kind) {
      case RoomKind.shelf:
        return ShelfRoom(room: room, onIndex: (k) => setState(() => _i = k));
      case RoomKind.wall:
        return Column(
          children: [
            Expanded(
              child: FloatingWall(
                items: room.items,
                layout: _wall,
                onOpen: (e, i) {
                  ref.sfx(Sfx.open);
                  Navigator.of(context).push(
                    FadeUpRoute(
                      builder: (_) => Lightbox(
                        items: room.items,
                        index: i,
                        cta: e.cta,
                        onOpen: room.onOpen,
                      ),
                    ),
                  );
                },
              ),
            ),
            WallControls(
              layout: _wall,
              onLayout: (l) {
                ref.sfx(Sfx.tick);
                Haptics.tap();
                setState(() => _wall = l);
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: FootRow(
                note: 'DRAG TO EXPLORE',
                onMore: room.onMore,
                moreLabel: room.moreLabel,
              ),
            ),
          ],
        );
      case RoomKind.stage:
        return Column(
          children: [
            Expanded(
              child: CurvedStage<ExploreItem>(
                items: room.items,
                controller: _pages,
                initialIndex: _i,
                label: room.label,
                itemLabel: (e) => '${e.title}. ${e.meta}',
                spec: room.spec,
                onSettle: (n) {
                  setState(() => _i = n);
                  Haptics.tap();
                  ref.sfx(Sfx.tick);
                },
                onOpen: (e, _) {
                  ref.sfx(Sfx.open);
                  room.onOpen(e);
                },
                itemBuilder: (_, e, _) => ItemFace(item: e, face: room.face),
              ),
            ),
            Caption(
              item: item,
              index: _i,
              count: room.items.length,
              moreLabel: room.moreLabel,
              onMore: room.onMore,
              onPrev: _i > 0 ? () => _go(_i - 1, room.items.length) : null,
              onNext: _i < room.items.length - 1
                  ? () => _go(_i + 1, room.items.length)
                  : null,
              onOpen: () {
                ref.sfx(Sfx.open);
                room.onOpen(item);
              },
            ),
          ],
        );
    }
  }

  List<SearchEntry> _searchEntries({
    required List<ContestSummary> contests,
    required List<RoomDef> rooms,
  }) {
    final kinds = {
      'contests': 'Contest',
      'events': 'Event',
      'practice': 'Practice',
      'art': 'Art',
      'books': 'Book',
      'reads': 'Read',
    };
    return [
      for (final r in rooms)
        if (r.id != 'contests')
          for (final e in r.items)
            SearchEntry(
              kind: kinds[r.id]!,
              title: e.title,
              subtitle: e.meta,
              image: e.image,
              onTap: () => r.onOpen(e),
            ),
      for (final c in {
        ...contests,
        ...?ref.read(dashboardProvider).data?.matched,
      })
        SearchEntry(
          kind: 'Contest',
          title: c.name,
          subtitle: c.typeLabel ?? c.type ?? '',
          image: c.imageUrl,
          onTap: () => _push(ContestDetailScreen(summary: c)),
        ),
    ];
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.sound,
    required this.cart,
    required this.student,
    required this.onSound,
    required this.onSearch,
    required this.onCart,
  });
  final bool sound;
  final int cart;
  final bool student;
  final VoidCallback onSound;
  final VoidCallback onSearch;
  final VoidCallback onCart;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              'EXPLORE',
              style: PtgText.display(
                18,
                weight: 700,
                color: Colors.white,
              ).copyWith(letterSpacing: 3),
            ),
          ),
        ),
        IconButton(
          tooltip: sound ? 'Turn sounds off' : 'Turn sounds on',
          onPressed: onSound,
          icon: Icon(
            sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            color: Colors.white70,
          ),
        ),
        IconButton(
          tooltip: 'Search',
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded, color: Colors.white),
        ),
        if (student)
          Badge(
            isLabelVisible: cart > 0,
            label: Text('$cart'),
            backgroundColor: Ptg.orange,
            textColor: Ptg.navy,
            child: IconButton(
              tooltip: 'Cart',
              onPressed: onCart,
              icon: const Icon(
                Icons.shopping_cart_outlined,
                color: Colors.white,
              ),
            ),
          ),
      ],
    ),
  );
}

/// 01 Contests · 02 Events …  like the style picker in the reference gallery.
class _Switcher extends StatelessWidget {
  const _Switcher({
    required this.rooms,
    required this.current,
    required this.onPick,
  });
  final List<RoomDef> rooms;
  final String? current;
  final void Function(RoomDef) onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 58,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Row(
        children: [
          for (var i = 0; i < rooms.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _pill(i),
          ],
        ],
      ),
    ),
  );

  Widget _pill(int i) {
    final r = rooms[i];
    final on = r.id == current;
    return Semantics(
      button: true,
      selected: on,
      label: r.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => onPick(r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Ptg.orange.withValues(alpha: .16) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? Ptg.orange : Colors.white24,
              width: on ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Text(
                '${i + 1}'.padLeft(2, '0'),
                style: PtgText.body(
                  11,
                  weight: 900,
                  color: on ? Ptg.orange : Colors.white38,
                ).copyWith(letterSpacing: 1),
              ),
              const SizedBox(width: 8),
              Text(
                r.label,
                style: PtgText.body(
                  13.5,
                  weight: 800,
                  color: on ? Colors.white : Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
