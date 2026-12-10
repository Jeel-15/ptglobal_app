import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../../cart/cart_state.dart';
import '../data/contest_models.dart';
import '../../../core/util/plural.dart';

({Color bg, Color fg}) statusColors(String? key) => switch (key) {
  'open' => (bg: Ptg.tintTeal, fg: Ptg.tealDark),
  'upcoming' => (bg: Ptg.tintOrange, fg: Ptg.orangeDark),
  'closed' || 'ended' => (bg: Ptg.tintNavy, fg: Ptg.muted),
  _ => (bg: Ptg.tintNavy, fg: Ptg.navySoft),
};

class Chip2 extends StatelessWidget {
  const Chip2(
    this.text, {
    super.key,
    this.bg = Ptg.tintNavy,
    this.fg = Ptg.navy,
  });
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(text, style: PtgText.body(12, weight: 800, color: fg)),
  );
}

/// List card. Fixed height keeps scrolling smooth and layout stable while
/// images load.
class ContestCard extends ConsumerWidget {
  const ContestCard({super.key, required this.c, required this.onTap});
  final ContestSummary c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inCart =
        !c.registered &&
        ref.watch(
          cartInfoProvider.select((i) => i.value?.has(c.uuid) ?? false),
        );
    final s = statusColors(c.statusKey);
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Ptg.line, width: 1.5),
          boxShadow: const [BoxShadow(color: Ptg.line, offset: Offset(0, 4))],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Hero(
              tag: 'contest-img-${c.id}',
              child: NetImage(
                c.imageUrl,
                width: 84,
                height: 84,
                radius: 16,
                fit: BoxFit.contain,
                fallback: Container(
                  color: Ptg.tintTeal,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: Ptg.teal,
                    size: 34,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (c.registered)
                        const Chip2(
                          'Joined',
                          bg: Ptg.tintOrange,
                          fg: Ptg.orangeDark,
                        )
                      else if (inCart)
                        const Chip2(
                          'In cart',
                          bg: Ptg.tintTeal,
                          fg: Ptg.tealDark,
                        )
                      else if (c.statusLabel != null)
                        Chip2(c.statusLabel!, bg: s.bg, fg: s.fg),
                      if (c.typeLabel != null) Chip2(c.typeLabel!),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.display(17, weight: 650, height: 1.18),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.event_rounded,
                        size: 15,
                        color: Ptg.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          c.daysLeft != null && c.registrationOpen
                              ? '${plural(c.daysLeft, 'day')} left · ${c.feeLabel ?? ''}'
                              : (c.registerBy ?? c.dateRange ?? ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PtgText.body(
                            13,
                            color: Ptg.muted,
                            weight: 700,
                          ),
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
    );
  }
}

class ContestCardSkeleton extends StatelessWidget {
  const ContestCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: const Row(
      children: [
        Skel(w: 84, h: 84, r: 16),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skel(w: 90, h: 20, r: 99),
              SizedBox(height: 12),
              Skel(h: 16),
              SizedBox(height: 8),
              Skel(w: 130, h: 12),
            ],
          ),
        ),
      ],
    ),
  );
}
