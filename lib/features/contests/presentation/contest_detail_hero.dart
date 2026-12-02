part of 'contest_detail_screen.dart';

/// Status chips, title and organiser line (shared by both hero styles).
class _HeroText extends StatelessWidget {
  const _HeroText({required this.detail});
  final ContestDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = detail.summary;
    final sc = statusColors(c.statusKey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (_statusLine(detail).isNotEmpty)
              Chip2(_statusLine(detail), bg: sc.bg, fg: sc.fg),
            if (c.typeLabel != null)
              Chip2(c.typeLabel!, bg: Colors.white24, fg: Colors.white),
            if (c.audienceLabel != null)
              Chip2(c.audienceLabel!, bg: Colors.white24, fg: Colors.white),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          c.name,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: PtgText.display(
            24,
            weight: 700,
            color: Colors.white,
            height: 1.12,
          ),
        ),
        if (detail.organisedBy != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'By ${detail.organisedBy}${detail.collaboration != null ? ' · with ${detail.collaboration}' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PtgText.body(12.5, weight: 700, color: Colors.white70),
            ),
          ),
      ],
    );
  }
}

/// Wide details banner shown whole (artwork), no dimming or star overlay.
class _ArtBanner extends StatelessWidget {
  const _ArtBanner({required this.img});
  final String img;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Ptg.navy),
      NetImage(img, fit: BoxFit.cover),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Color(0x66000000), Colors.transparent],
          ),
        ),
      ),
    ],
  );
}

/// Navy block under an artwork banner holding the title and chips.
class _HeroInfo extends StatelessWidget {
  const _HeroInfo({required this.detail});
  final ContestDetail detail;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Ptg.navy, Ptg.navyDeep],
      ),
    ),
    child: _HeroText(detail: detail),
  );
}

class _HeroBackdrop extends StatelessWidget {
  const _HeroBackdrop({
    required this.detail,
    required this.extras,
    required this.topPad,
  });
  final ContestDetail detail;
  final ContestExtras extras;
  final double topPad;

  @override
  Widget build(BuildContext context) {
    final c = detail.summary;
    final img = detail.banner ?? extras.video?.poster ?? c.imageUrl;
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Ptg.navyDeep, Ptg.navy, Color(0xFF0D3552)],
            ),
          ),
        ),
        const StarField(count: 22),
        if (img != null)
          Opacity(opacity: .38, child: NetImage(img, fit: BoxFit.cover)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xE6101A33)],
              stops: [.35, 1],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 16,
          child: _HeroText(detail: detail),
        ),
      ],
    );
  }
}

/// "This contest includes": fee, levels, register-by, results as scannable
/// cards instead of a paragraph.
class _Facts extends StatelessWidget {
  const _Facts({required this.detail});
  final ContestDetail detail;

  @override
  Widget build(BuildContext context) {
    final c = detail.summary;
    final items = <(IconData, String, String)>[
      (
        Icons.payments_rounded,
        'Entry fee',
        detail.feeTotalLabel ?? c.feeLabel ?? '—',
      ),
      if (detail.levels.isNotEmpty)
        (Icons.stairs_rounded, 'Levels', '${detail.levels.length}'),
      if (detail.extras.format != null)
        (Icons.category_rounded, 'Format', detail.extras.format!),
      (
        Icons.event_available_rounded,
        'Register by',
        prettyDate(detail.registrationEndAt) ?? c.registerBy ?? 'Open',
      ),
      (
        Icons.emoji_events_rounded,
        'Results',
        prettyDate(detail.resultDate) ?? 'After contest',
      ),
    ];
    // Grows with the system font size so values never overflow the card.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SizedBox(
      height: 62 + 40 * scale.clamp(1.0, 1.6),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => Container(
          width: 128,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Ptg.line, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(items[i].$1, size: 16, color: Ptg.teal),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      items[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PtgText.body(11.5, color: Ptg.muted, weight: 800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    items[i].$3,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(
                      items[i].$3.length > 11 ? 13.5 : 16,
                      weight: 700,
                      height: 1.12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
