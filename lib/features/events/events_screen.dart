import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'event_data.dart';
import 'event_detail_screen.dart';

/// Events: Upcoming and Past, grouped by month, loading as you scroll.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsState();
}

class _EventsState extends ConsumerState<EventsScreen> {
  late final Paged<EventCardData> _paged;
  final _search = TextEditingController();
  int _tab = 0; // 0 upcoming, 1 past
  String _q = '';

  @override
  void initState() {
    super.initState();
    _paged = Paged<EventCardData>((page) async {
      final r = await ref
          .read(eventRepoProvider)
          .list(page: page, when: _tab == 0 ? 'upcoming' : 'past', q: _q);
      return PageResult(r.items, r.lastPage);
    })..reset();
  }

  @override
  void dispose() {
    _paged.dispose();
    _search.dispose();
    super.dispose();
  }

  void _pick(int i) {
    if (i == _tab) return;
    _tab = i;
    _paged.reset();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Ptg.cream,
    body: SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: _paged,
        builder: (context, _) {
          final items = _paged.items;
          // The soonest upcoming event gets the big card, unless searching.
          final feature = _tab == 0 && _q.isEmpty && items.isNotEmpty
              ? items.first
              : null;
          final rest = feature == null ? items : items.skip(1).toList();
          final rows = <Object>[];
          String? month;
          for (final e in rest) {
            final m = e.startsAt == null
                ? 'Date to be announced'
                : DateFormat('MMMM y').format(e.startsAt!);
            if (m != month) {
              month = m;
              rows.add(m);
            }
            rows.add(e);
          }
          return RefreshIndicator(
            color: Ptg.teal,
            onRefresh: _paged.reset,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
                    child: Row(
                      children: [
                        const BackButton(),
                        Expanded(
                          child: Text(
                            'Events',
                            style: PtgText.display(26, weight: 700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) {
                        if (v.isEmpty && _q.isNotEmpty) {
                          _q = '';
                          _paged.reset();
                        }
                      },
                      onSubmitted: (v) {
                        _q = v.trim();
                        _paged.reset();
                      },
                      decoration: InputDecoration(
                        hintText: 'Search events',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(color: Ptg.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: const BorderSide(
                            color: Ptg.line,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: ChipStrip(
                    labels: const ['Upcoming', 'Past'],
                    selected: _tab,
                    onPick: _pick,
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 14)),
                if (feature != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: _Feature(event: feature),
                    ),
                  ),
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    if (row is String) {
                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          i == 0 ? 4 : 18,
                          20,
                          8,
                        ),
                        child: Text(
                          row,
                          style: PtgText.body(
                            14,
                            weight: 900,
                            color: Ptg.muted,
                          ),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: EventTile(event: row as EventCardData),
                    );
                  },
                ),
                PagedFooter(
                  paged: _paged,
                  emptyTitle: _tab == 0
                      ? 'No upcoming events'
                      : 'No past events',
                  emptyBody: _q.isEmpty
                      ? 'New events will show here when they are published.'
                      : 'Nothing matches "$_q". Try another word.',
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

void _open(BuildContext context, EventCardData e) => Navigator.of(
  context,
).push(FadeUpRoute(builder: (_) => EventDetailScreen(uuid: e.uuid)));

/// Pill that says how the event stands: full, closed, few seats, past.
Widget? statusPill(EventCardData e) {
  final past = e.endsAt != null
      ? e.endsAt!.isBefore(DateTime.now())
      : (e.startsAt?.isBefore(DateTime.now()) ?? false);
  if (past) return const Pill('Ended', color: Ptg.muted, fill: Ptg.line);
  return switch (e.status) {
    'full' => const Pill('Full', color: Ptg.dangerDark, fill: Ptg.tintOrange),
    'closed' => const Pill('Closed', color: Ptg.muted, fill: Ptg.line),
    _ when e.spotsLeft != null && e.spotsLeft! > 0 && e.spotsLeft! <= 10 =>
      Pill('${e.spotsLeft} left', color: Ptg.orangeDark, fill: Ptg.tintOrange),
    _ => null,
  };
}

class _Feature extends StatelessWidget {
  const _Feature({required this.event});
  final EventCardData event;

  @override
  Widget build(BuildContext context) {
    final s = event.startsAt;
    final pill = statusPill(event);
    return Pressable(
      onTap: () => _open(context, event),
      scale: .98,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Poster(
              title: event.title,
              url: event.banner,
              width: double.infinity,
              height: 250,
              radius: 0,
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black87],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Pill(
                s == null ? 'Coming soon' : startsInShort(s),
                color: Ptg.navy,
                fill: Colors.white,
                icon: Icons.bolt_rounded,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: _FeatureText(event, pill),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureText extends StatelessWidget {
  const _FeatureText(this.event, this.pill);
  final EventCardData event;
  final Widget? pill;

  @override
  Widget build(BuildContext context) {
    final s = event.startsAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          event.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: PtgText.display(24, weight: 700, color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(
          [
            if (s != null) DateFormat('EEE, d MMM · h:mm a').format(s),
            event.placeLabel,
          ].join('  ·  '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: PtgText.body(13.5, weight: 800, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              event.feeLabel,
              color: Ptg.navy,
              fill: event.isPaid ? Ptg.orangeLight : Ptg.tintTeal,
            ),
            ?pill,
          ],
        ),
      ],
    );
  }
}

/// "Today", "Tomorrow", "In 5 days" for the big card.
String startsInShort(DateTime start, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final days = DateTime(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (days <= 0) return start.isAfter(n) ? 'Today' : 'Happening now';
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}

/// A row of the list, also used for "Related events".
class EventTile extends StatelessWidget {
  const EventTile({super.key, required this.event});
  final EventCardData event;

  @override
  Widget build(BuildContext context) {
    final s = event.startsAt;
    final pill = statusPill(event);
    return Pressable(
      onTap: () => _open(context, event),
      scale: .98,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Ptg.line, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Poster(
                  title: event.title,
                  url: event.banner,
                  width: 88,
                  height: 104,
                  radius: 16,
                ),
                if (s != null)
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat('d').format(s),
                            style: PtgText.display(17, weight: 700),
                          ),
                          Text(
                            DateFormat('MMM').format(s).toUpperCase(),
                            style: PtgText.body(
                              10.5,
                              weight: 900,
                              color: Ptg.orangeDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s == null
                        ? 'Date to be announced'
                        : DateFormat('EEE, d MMM · h:mm a').format(s),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(12.5, weight: 900, color: Ptg.tealDark),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(17, weight: 700),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        event.isOnline
                            ? Icons.videocam_rounded
                            : Icons.location_on_rounded,
                        size: 15,
                        color: Ptg.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          event.placeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PtgText.body(
                            13,
                            color: Ptg.muted,
                            weight: 800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Pill(
                        event.feeLabel,
                        color: event.isPaid ? Ptg.orangeDark : Ptg.tealDark,
                        fill: event.isPaid ? Ptg.tintOrange : Ptg.tintTeal,
                      ),
                      ?pill,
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
