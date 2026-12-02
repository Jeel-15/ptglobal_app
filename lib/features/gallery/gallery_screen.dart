import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../explore/kit.dart';
import '../explore/poster.dart';
import 'art_data.dart';
import 'artwork_screen.dart';

/// The Art Exhibition, hung like a gallery wall: dark room, uneven tiles.
class GalleryScreen extends ConsumerStatefulWidget {
  const GalleryScreen({super.key});

  @override
  ConsumerState<GalleryScreen> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<GalleryScreen> {
  late final Paged<ArtCard> _paged;
  String? _type;
  bool _winners = false;

  @override
  void initState() {
    super.initState();
    _paged = Paged<ArtCard>((page) async {
      final r = await ref
          .read(apiProvider)
          .get(
            '/gallery',
            query: {'page': page, 'type': ?_type, if (_winners) 'winners': 1},
          );
      return PageResult(
        [for (final j in asMapList(r.data['entries'])) ArtCard.fromJson(j)],
        asInt((r.meta ?? const {})['last_page']) ?? 1,
        {'types': asMapList(r.data['types'])},
      );
    })..reset();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Ptg.room,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _paged,
          builder: (context, _) {
            final types = asMapList(_paged.extra['types']);
            final labels = [
              'All',
              for (final t in types) asStr(t['name']) ?? '',
              'Winners',
            ];
            final selected = _winners
                ? labels.length - 1
                : _type == null
                ? 0
                : 1 + types.indexWhere((t) => asStr(t['code']) == _type);
            final items = _paged.items;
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
                          const BackButton(color: Colors.white),
                          Expanded(
                            child: Text(
                              'Art Exhibition',
                              style: PtgText.display(
                                26,
                                weight: 700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                      child: Text(
                        'Standout paintings and artwork from our contests. '
                        'Like your favourites; some pieces are open to buy.',
                        style: PtgText.body(
                          13.5,
                          weight: 700,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: ChipStrip(
                      onDark: true,
                      labels: labels,
                      selected: selected < 0 ? 0 : selected,
                      onPick: (i) {
                        _winners = i == labels.length - 1;
                        _type = (i == 0 || _winners)
                            ? null
                            : asStr(types[i - 1]['code']);
                        _paged.reset();
                      },
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 14)),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    sliver: SliverMasonryGrid.count(
                      crossAxisCount: MediaQuery.sizeOf(context).width > 700
                          ? 3
                          : 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childCount: items.length,
                      itemBuilder: (context, i) => _ArtTile(
                        entry: items[i],
                        // Uneven heights make the wall; same piece, same height.
                        height: const [210.0, 270.0, 240.0, 300.0][i % 4],
                      ),
                    ),
                  ),
                  PagedFooter(
                    paged: _paged,
                    onDark: true,
                    emptyTitle: 'No artwork here yet',
                    emptyBody: 'Exhibited entries will appear on this wall.',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _ArtTile extends StatelessWidget {
  const _ArtTile({required this.entry, required this.height});
  final ArtCard entry;
  final double height;

  @override
  Widget build(BuildContext context) {
    final uuid = entry.uuid;
    final title = entry.title;
    final badge = entry.badge;
    final winner = entry.isWinner;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(FadeUpRoute(builder: (_) => ArtworkScreen(uuid: uuid))),
      scale: .97,
      child: Semantics(
        label:
            '$title by ${entry.student}'
            '${badge == null ? '' : ', $badge'}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              Hero(
                tag: 'art-$uuid',
                child: Poster(
                  title: title,
                  url: entry.imageUrl,
                  width: double.infinity,
                  height: height,
                  radius: 0,
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(0, .1),
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Pill(
                    badge,
                    color: Ptg.navy,
                    fill: winner ? Ptg.orangeLight : Colors.white,
                    icon: winner ? Icons.emoji_events_rounded : null,
                  ),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PtgText.display(
                        15.5,
                        weight: 700,
                        color: Colors.white,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.student,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PtgText.body(
                              12,
                              weight: 800,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.favorite_rounded,
                          size: 13,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${entry.likes}',
                          style: PtgText.body(
                            12,
                            weight: 800,
                            color: Colors.white70,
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
      ),
    );
  }
}
