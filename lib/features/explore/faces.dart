import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import 'poster.dart';
import 'room.dart';

/// Draws one card for an [ExploreItem], full size. Pictures first: a card with
/// no picture gets a drawn poster with the title printed on it.
class ItemFace extends StatelessWidget {
  const ItemFace({super.key, required this.item, required this.face});
  final ExploreItem item;
  final Face face;

  @override
  Widget build(BuildContext context) {
    final r = switch (face) {
      Face.book => 10.0,
      _ => 20.0,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: switch (face) {
        Face.poster => _Poster(item: item),
        Face.ticket => _Ticket(item: item),
        Face.read => _Read(item: item),
        Face.book => _Book(item: item),
      },
    );
  }
}

class _Art extends StatelessWidget {
  const _Art({required this.item, this.printTitle = true});
  final ExploreItem item;
  final bool printTitle;

  @override
  Widget build(BuildContext context) {
    final (ground, _, _) = Poster.colorsFor(item.title);
    final ink = ground == Ptg.navy ? Colors.white : Ptg.navy;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // The drawn poster is always underneath: it shows while the picture loads
    // and stays if the picture is missing or broken.
    return Stack(
      fit: StackFit.expand,
      children: [
        Poster(
          title: item.title,
          url: null,
          width: double.infinity,
          height: double.infinity,
          radius: 0,
        ),
        if (printTitle)
          LayoutBuilder(
            builder: (_, c) {
              final fs = (c.maxWidth * .1).clamp(9.0, 24.0);
              return Padding(
                padding: EdgeInsets.all((c.maxWidth * .08).clamp(6.0, 18.0)),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    item.title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(fs, weight: 700, color: ink),
                  ),
                ),
              );
            },
          ),
        if (item.image != null)
          CachedNetworkImage(
            imageUrl: item.image!,
            fit: BoxFit.cover,
            memCacheWidth: (420 * dpr).round().clamp(200, 900),
            fadeInDuration: const Duration(milliseconds: 420),
            placeholder: (_, _) => const SizedBox.shrink(),
            errorWidget: (_, _, _) => const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: Ptg.orange,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text.toUpperCase(),
      style: PtgText.body(
        10,
        weight: 900,
        color: Ptg.navy,
      ).copyWith(letterSpacing: 1),
    ),
  );
}

class _Poster extends StatelessWidget {
  const _Poster({required this.item});
  final ExploreItem item;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _Art(item: item),
      if (item.badge != null)
        Positioned(left: 12, top: 12, child: _Badge(item.badge!)),
    ],
  );
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.item});
  final ExploreItem item;

  @override
  Widget build(BuildContext context) {
    final d = item.date;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Art(item: item, printTitle: false),
        // The date, big, like the stub of a ticket.
        Positioned(
          left: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
            decoration: const BoxDecoration(
              color: Ptg.orange,
              borderRadius: BorderRadius.only(bottomRight: Radius.circular(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d == null ? 'SOON' : DateFormat('dd').format(d),
                  style: PtgText.display(34, weight: 700, color: Ptg.navy),
                ),
                if (d != null)
                  Text(
                    DateFormat('MMM').format(d).toUpperCase(),
                    style: PtgText.body(
                      12,
                      weight: 900,
                      color: Ptg.navy,
                    ).copyWith(letterSpacing: 1.6),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            color: Ptg.navy,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.display(17, weight: 700, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  item.meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PtgText.body(12, weight: 800, color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Read extends StatelessWidget {
  const _Read({required this.item});
  final ExploreItem item;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(child: _Art(item: item, printTitle: false)),
      Container(
        width: double.infinity,
        color: Ptg.navy,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.badge != null)
              Text(
                item.badge!.toUpperCase(),
                style: PtgText.body(
                  10,
                  weight: 900,
                  color: Ptg.orange,
                ).copyWith(letterSpacing: 1.4),
              ),
            Text(
              item.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: PtgText.display(16, weight: 700, color: Colors.white),
            ),
            if (item.meta.isNotEmpty)
              Text(
                item.meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PtgText.body(12, weight: 800, color: Colors.white70),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Book extends StatelessWidget {
  const _Book({required this.item});
  final ExploreItem item;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _Art(item: item),
      // The spine: a darker strip with a thin highlight, like a real cover.
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: 14,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .28),
            border: Border(
              right: BorderSide(color: Colors.white.withValues(alpha: .22)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// A softly blurred, darkened copy of the active picture behind everything.
/// It decodes tiny and is scaled up, so it is cheap and already blurry.
/// Soft scrims at the top and bottom melt it into the status bar and the
/// floating bar, so there is no visible edge anywhere.
class Backdrop extends StatelessWidget {
  const Backdrop({
    super.key,
    required this.title,
    required this.image,
    this.plain = false,
  });
  final String title;
  final String? image;

  /// Just the room colour (the wall and the shelf bring their own scene).
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final (ground, _, _) = Poster.colorsFor(title);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Ptg.room),
        if (!plain)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 700),
            child: SizedBox.expand(
              key: ValueKey('$title|$image'),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: ground.withValues(alpha: .4)),
                  if (image != null)
                    Opacity(
                      opacity: .5,
                      child: CachedNetworkImage(
                        imageUrl: image!,
                        fit: BoxFit.cover,
                        memCacheWidth: 90,
                        filterQuality: FilterQuality.low,
                        fadeInDuration: Duration.zero,
                        errorWidget: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ColoredBox(color: Ptg.room.withValues(alpha: .72)),
                ],
              ),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 150,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Ptg.room, Ptg.room.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 190,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Ptg.room, Ptg.room.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
