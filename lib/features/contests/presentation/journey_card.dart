import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/files.dart';

import '../../../core/feedback.dart';
import '../../../core/theme.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../../home/data/dashboard.dart';
import '../data/contest_models.dart';
import '../data/contest_repository.dart';
import '../../results/results_screens.dart';
import 'contest_card.dart';
import 'contest_detail_screen.dart';

void openJourney(BuildContext context, Journey j) {
  final c = ContestSummary(
    id: 0,
    uuid: j.contestUuid,
    slug: j.slug ?? '',
    name: j.contestName,
    imageUrl: j.image,
  );
  Navigator.of(
    context,
  ).push(FadeUpRoute(builder: (_) => ContestDetailScreen(summary: c)));
}

String niceStatus(String? s) => (s ?? '')
    .replaceAll('_', ' ')
    .replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());

/// A registered contest with its level progress. [full] adds the level steps
/// (My contests); compact is used on Home ("Continue contests").
class JourneyCard extends StatelessWidget {
  const JourneyCard({super.key, required this.j, this.full = false});
  final Journey j;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final orange = j.tone == 'orange';
    return Pressable(
      onTap: () => openJourney(context, j),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Ptg.line, width: 1.5),
          boxShadow: const [BoxShadow(color: Ptg.line, offset: Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NetImage(
                  j.image,
                  width: 52,
                  height: 52,
                  radius: 14,
                  fit: BoxFit.contain,
                  fallback: Container(
                    color: Ptg.tintTeal,
                    child: const Icon(Icons.flag_rounded, color: Ptg.teal),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        j.contestName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: PtgText.display(17, weight: 650, height: 1.18),
                      ),
                      if (j.category != null)
                        Text(
                          j.category!,
                          style: PtgText.body(
                            12.5,
                            color: Ptg.muted,
                            weight: 700,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (j.progressLabel != null)
                  Chip2(
                    j.progressLabel!,
                    bg: orange ? Ptg.tintOrange : Ptg.tintNavy,
                    fg: orange ? Ptg.orangeDark : Ptg.navy,
                  ),
                if (full && j.status != null) Chip2(niceStatus(j.status)),
                if (full && j.paymentStatus != null)
                  Chip2(
                    niceStatus(j.paymentStatus),
                    bg: Ptg.tintTeal,
                    fg: Ptg.tealDark,
                  ),
                if (full && j.srn != null) Chip2('SRN ${j.srn}'),
              ],
            ),
            if ((j.summary ?? j.headline) != null) ...[
              const SizedBox(height: 10),
              Text(
                full ? (j.headline ?? j.summary!) : (j.summary ?? j.headline!),
                maxLines: full ? 4 : 2,
                overflow: TextOverflow.ellipsis,
                style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
              ),
            ],
            if (j.totalLevels > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SegmentedProgress(
                      count: j.totalLevels.clamp(1, 12),
                      value: j.doneCount.toDouble(),
                      animate: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${j.doneCount}/${j.totalLevels} levels',
                    style: PtgText.body(12.5, weight: 800),
                  ),
                ],
              ),
            ],
            if (full) ...[
              const SizedBox(height: 14),
              for (final l in j.levels) _LevelStep(l, j),
            ],
          ],
        ),
      ),
    );
  }
}

class _LevelStep extends ConsumerWidget {
  const _LevelStep(this.l, this.j);
  final JourneyLevel l;
  final Journey j;

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> m,
  ) async {
    void toast(String t) => showToast(context, t);
    if (m['locked'] == true) {
      toast('Pass the previous level to unlock this reading material.');
      return;
    }
    toast('Opening ${m['title'] ?? 'reading material'}…');
    try {
      final uuid =
          j.contestUuid ??
          await ref
              .read(contestRepoProvider)
              .resolveUuid(
                ContestSummary(id: 0, slug: j.slug ?? '', name: j.contestName),
              );
      final err = await openApiFile(
        ref,
        '/contests/$uuid/reading/${m['id']}',
        'reading-${m['id']}.pdf',
      );
      if (err != null && context.mounted) toast(err);
    } catch (_) {
      if (context.mounted) toast('Could not open the reading material.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = l.done
        ? Ptg.teal
        : l.current
        ? Ptg.orange
        : l.failed
        ? Ptg.danger
        : Ptg.lineDark;
    final icon = l.done
        ? Icons.check_rounded
        : l.current
        ? Icons.play_arrow_rounded
        : l.failed
        ? Icons.close_rounded
        : Icons.lock_rounded;
    final body = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Level ${l.index} · ${l.name}',
                  style: PtgText.body(14.5, weight: 800),
                ),
                Text(
                  [
                    l.status,
                    if (l.percent != null) 'Score ${l.percent!.round()}%',
                    if (l.passMark != null) 'Pass ${l.passMark}%',
                  ].where((e) => e.isNotEmpty).join(' · '),
                  style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                ),
                if (l.locked && l.lockReason != null)
                  Text(
                    l.lockReason!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(12, color: Ptg.orangeDark, weight: 700),
                  ),
                if (l.attemptUuid != null && (l.done || l.failed))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'View submission ›',
                      style: PtgText.body(
                        12.5,
                        color: Ptg.tealDark,
                        weight: 850,
                      ),
                    ),
                  ),
                for (final m in l.materials)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _open(context, ref, m),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 2),
                      child: Row(
                        children: [
                          Icon(
                            m['locked'] == true
                                ? Icons.lock_outline_rounded
                                : Icons.menu_book_rounded,
                            size: 15,
                            color: Ptg.tealDark,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${m['title'] ?? 'Reading material'}',
                              style: PtgText.body(
                                12.5,
                                color: Ptg.tealDark,
                                weight: 800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final attempt = l.attemptUuid;
    final uuid = j.contestUuid;
    if (attempt != null && uuid != null && (l.done || l.failed)) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          FadeUpRoute(
            builder: (_) => ResultScreen(
              contestUuid: uuid,
              attemptUuid: attempt,
              levelName: l.name,
            ),
          ),
        ),
        child: body,
      );
    }
    return body;
  }
}
