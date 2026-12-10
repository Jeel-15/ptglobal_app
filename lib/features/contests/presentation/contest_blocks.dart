import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme.dart';
import '../../../core/util/dates.dart';
import '../../../core/ui.dart';
import '../../../core/widgets.dart';
import '../../gallery/artwork_screen.dart';
import '../data/contest_extras.dart';
import '../data/contest_models.dart';
import 'contest_card.dart';
import '../../../core/util/plural.dart';

/// Reusable contest-page blocks fed by `GET /contests/{uuid}`.

// ---------------------------------------------------------------- related

class RelatedStrip extends StatelessWidget {
  const RelatedStrip({
    super.key,
    required this.title,
    required this.items,
    required this.onOpen,
  });
  final String title;
  final List<SideContest> items;
  final void Function(SideContest) onOpen;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(title, style: PtgText.display(20, weight: 700)),
          ),
          SizedBox(
            // Image plus text that grows with the phone's font size.
            height:
                82 +
                124 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final c = items[i];
                return Pressable(
                  onTap: () => onOpen(c),
                  child: Container(
                    width: 220,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Ptg.line, width: 1.5),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 82,
                          width: double.infinity,
                          child: NetImage(
                            c.imageUrl,
                            fit: BoxFit.cover,
                            fallback: Container(
                              color: Ptg.tintTeal,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.emoji_events_rounded,
                                color: Ptg.teal,
                                size: 32,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: PtgText.body(
                                  14.5,
                                  weight: 850,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                children: [
                                  if (c.typeLabel != null) Chip2(c.typeLabel!),
                                  if (c.feeLabel != null)
                                    Chip2(
                                      c.feeLabel!,
                                      bg: Ptg.tintTeal,
                                      fg: Ptg.tealDark,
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
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Website feed (articles / events / books). Opens on the website until the
/// native modules exist.
class DiscoverStrip extends StatelessWidget {
  const DiscoverStrip({super.key, required this.items});
  final List<DiscoverItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('From PTGLOBALEDU', style: PtgText.display(20, weight: 700)),
          const SizedBox(height: 12),
          for (final d in items.take(4))
            Pressable(
              onTap: d.url == null
                  ? null
                  : () => launchUrl(
                      Uri.parse(d.url!),
                      mode: LaunchMode.externalApplication,
                    ),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Ptg.line, width: 1.5),
                ),
                child: Row(
                  children: [
                    NetImage(
                      d.imageUrl,
                      width: 58,
                      height: 58,
                      radius: 12,
                      fallback: Container(
                        color: Ptg.tintOrange,
                        child: const Icon(
                          Icons.article_rounded,
                          color: Ptg.orangeDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.type.toUpperCase(),
                            style: PtgText.body(
                              11,
                              weight: 850,
                              color: Ptg.orangeDark,
                              spacing: .6,
                            ),
                          ),
                          Text(
                            d.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PtgText.body(14.5, weight: 800, height: 1.2),
                          ),
                          if (d.meta != null)
                            Text(
                              d.meta!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PtgText.body(
                                12,
                                color: Ptg.muted,
                                weight: 700,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: Ptg.muted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- levels

class LevelCard extends StatefulWidget {
  const LevelCard({super.key, required this.l, this.onOpenResult, this.note});
  final ContestLevel l;

  /// Why the level is locked (e.g. "Opens 16 Dec 2026").
  final String? note;
  final VoidCallback? onOpenResult;

  @override
  State<LevelCard> createState() => _LevelCardState();
}

class _LevelCardState extends State<LevelCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final (label, bg, fg) = switch (l.state) {
      'is-open' => ('Open', Ptg.tintTeal, Ptg.tealDark),
      'is-passed' => ('Passed', Ptg.tintTeal, Ptg.tealDark),
      'is-failed' => ('Not passed', Ptg.dangerTint, Ptg.dangerDark),
      'is-locked' => ('Locked', Ptg.tintNavy, Ptg.muted),
      _ => ('', Ptg.tintNavy, Ptg.muted),
    };
    final num = l.name.replaceAll(RegExp(r'[^0-9]'), '');
    final hasInstr = (l.instructionsHtml ?? '').trim().isNotEmpty;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Ptg.line, width: 1.5),
        boxShadow: const [BoxShadow(color: Ptg.line, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Ptg.tintTeal,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  num.isEmpty ? 'L' : num,
                  style: PtgText.display(20, color: Ptg.tealDark),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(l.name, style: PtgText.display(18, weight: 700)),
              ),
              if (label.isNotEmpty) Chip2(label, bg: bg, fg: fg),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (l.questionsCount != null)
                Chip2(plural(l.questionsCount, 'question')),
              if (l.durationMinutes != null) Chip2('${l.durationMinutes} min'),
              if (l.passPercent != null) Chip2('Pass ${l.passPercent}%'),
              if (l.maxAttempts != null)
                Chip2('Attempt ${l.attemptsUsed}/${l.maxAttempts}'),
              if (l.certificate)
                const Chip2(
                  'Certificate',
                  bg: Ptg.tintOrange,
                  fg: Ptg.orangeDark,
                ),
            ],
          ),
          if (widget.note != null) ...[
            const SizedBox(height: 10),
            Text(
              widget.note!,
              style: PtgText.body(13, color: Ptg.orangeDark, weight: 800),
            ),
          ],
          if (hasInstr) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => setState(() => _open = !_open),
              child: Row(
                children: [
                  Text(
                    _open ? 'Hide instructions' : 'Instructions',
                    style: PtgText.body(13.5, weight: 850, color: Ptg.tealDark),
                  ),
                  Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: Ptg.tealDark,
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: Ptg.base,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: HtmlLite(l.instructionsHtml!, size: 14.5),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
          if (l.state == 'is-open' && l.attemptsUsed > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Ptg.teal,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.maxAttempts != null
                        ? 'Your last attempt was submitted. ${(l.maxAttempts! - l.attemptsUsed).clamp(0, 99)} retake(s) left.'
                        : 'Your last attempt was submitted.',
                    style: PtgText.body(13, color: Ptg.tealDark, weight: 800),
                  ),
                ),
              ],
            ),
          ],
          if (widget.onOpenResult != null &&
              l.attemptUuid != null &&
              (l.state == 'is-passed' ||
                  l.state == 'is-failed' ||
                  (l.state == 'is-open' && l.attemptsUsed > 0))) ...[
            const SizedBox(height: 12),
            ChunkyButton.secondary(
              label: l.state == 'is-open' ? 'View last result' : 'View result',
              icon: Icons.leaderboard_rounded,
              height: 44,
              onPressed: widget.onOpenResult,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Ready to begin?" confirmation before a quiz level starts (web parity).
Future<bool> confirmStart(
  BuildContext context, {
  required String contestName,
  required ContestLevel? level,
  required String levelName,
  required bool resuming,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                resuming ? 'Resume $levelName' : 'Ready to begin?',
                style: PtgText.display(24, weight: 700),
              ),
              const SizedBox(height: 4),
              Text(
                '$contestName · $levelName',
                style: PtgText.body(14, color: Ptg.muted, weight: 700),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat('${level?.questionsCount ?? '—'}', 'Questions'),
                  _Stat('${level?.durationMinutes ?? '—'}', 'Minutes'),
                  _Stat(
                    level?.passPercent == null ? '—' : '${level!.passPercent}%',
                    'To pass',
                  ),
                ],
              ),
              if ((level?.instructionsHtml ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Ptg.tintOrange,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: HtmlLite(level!.instructionsHtml!, size: 14.5),
                ),
              ],
              const SizedBox(height: 14),
              for (final t in const [
                'The timer starts now and keeps running if you leave.',
                'Answers save automatically. You can go back and change them.',
                'Submit before time ends; unanswered questions score zero.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: Ptg.teal,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          t,
                          style: PtgText.body(
                            13.5,
                            color: Ptg.muted,
                            weight: 700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ChunkyButton.secondary(
                      label: 'Not now',
                      height: 50,
                      onPressed: () => Navigator.pop(c, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ChunkyButton(
                      label: resuming ? 'Resume' : 'Start',
                      height: 50,
                      onPressed: () => Navigator.pop(c, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return ok == true;
}

class _Stat extends StatelessWidget {
  const _Stat(this.v, this.l);
  final String v, l;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Ptg.tintTeal,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(v, style: PtgText.display(22, weight: 700, color: Ptg.tealDark)),
          Text(l, style: PtgText.body(12, weight: 800, color: Ptg.tealDark)),
        ],
      ),
    ),
  );
}

// ------------------------------------------------- gallery + ceremony

class GalleryGrid extends StatelessWidget {
  const GalleryGrid({super.key, required this.cards});
  final List<GalleryCard> cards;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 2,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: .82,
    children: [
      for (final g in cards)
        GestureDetector(
          onTap: g.inGallery && g.uuid != null
              ? () => Navigator.of(context).push(
                  FadeUpRoute(builder: (_) => ArtworkScreen(uuid: g.uuid!)),
                )
              : null,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Ptg.line, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetImage(
                        g.imageUrl,
                        fit: BoxFit.cover,
                        fallback: Container(
                          color: Ptg.tintOrange,
                          child: const Icon(
                            Icons.palette_rounded,
                            color: Ptg.orangeDark,
                            size: 34,
                          ),
                        ),
                      ),
                      if (g.rank != null)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Ptg.orange,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '#${g.rank}',
                              style: PtgText.body(
                                12,
                                weight: 850,
                                color: Ptg.navy,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (g.title != null)
                        Text(
                          g.title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PtgText.body(13.5, weight: 850),
                        ),
                      if (g.student != null)
                        Text(
                          g.student!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PtgText.body(
                            12,
                            color: Ptg.muted,
                            weight: 700,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class CeremonyCard extends StatelessWidget {
  const CeremonyCard({super.key, required this.c});
  final Ceremony c;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.heroUrl != null)
          SizedBox(
            height: 160,
            width: double.infinity,
            child: NetImage(c.heroUrl, fit: BoxFit.cover),
          ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.title ?? 'Award ceremony',
                style: PtgText.display(20, weight: 700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (c.date != null)
                    Chip2(
                      prettyDate(c.date)!,
                      bg: Ptg.tintOrange,
                      fg: Ptg.orangeDark,
                    ),
                  if (c.venue != null) Chip2(c.venue!),
                ],
              ),
              if (c.intro != null) ...[
                const SizedBox(height: 10),
                Text(
                  c.intro!,
                  style: PtgText.body(14.5, color: Ptg.muted, height: 1.5),
                ),
              ],
              for (final s in c.sections) ...[
                const SizedBox(height: 16),
                if (s.heading.isNotEmpty)
                  Text(s.heading, style: PtgText.display(17, weight: 700)),
                const SizedBox(height: 8),
                if (s.bodyHtml != null && s.bodyHtml!.isNotEmpty)
                  HtmlLite(s.bodyHtml!, size: 14.5),
                if (s.kind == 'gallery')
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final i in s.items)
                        if (i['image_url'] != null)
                          SizedBox(
                            width: 96,
                            height: 96,
                            child: NetImage('${i['image_url']}', radius: 14),
                          ),
                    ],
                  )
                else
                  for (final i in s.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (i['title'] != null)
                            Text(
                              '${i['title']}',
                              style: PtgText.body(14.5, weight: 850),
                            ),
                          if (i['subtitle'] != null)
                            Text(
                              '${i['subtitle']}',
                              style: PtgText.body(
                                13,
                                color: Ptg.tealDark,
                                weight: 800,
                              ),
                            ),
                          if (i['body'] != null)
                            Text(
                              '${i['body']}',
                              style: PtgText.body(13.5, color: Ptg.muted),
                            ),
                        ],
                      ),
                    ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Long content collapses to [collapsedHeight] with a fade and "Read more".
/// Short content is shown in full with no toggle. The child's real height is
/// measured, so there is never an empty gap or an unbounded-height layout.
class ExpandableBlock extends StatefulWidget {
  const ExpandableBlock({
    super.key,
    required this.child,
    this.collapsedHeight = 250,
  });
  final Widget child;
  final double collapsedHeight;

  @override
  State<ExpandableBlock> createState() => _ExpandableBlockState();
}

class _ExpandableBlockState extends State<ExpandableBlock> {
  final _key = GlobalKey();
  double? _full;
  bool _open = false;

  void _measure() {
    final h = _key.currentContext?.size?.height;
    if (h != null && h != _full && mounted) setState(() => _full = h);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  Widget build(BuildContext context) {
    final needsToggle = _full != null && _full! > widget.collapsedHeight + 40;
    final collapsed = needsToggle && !_open;
    final content = NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(key: _key, child: widget.child),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: Ptg.base,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: collapsed
              ? SizedBox(
                  height: widget.collapsedHeight,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, .7, 1],
                    ).createShader(r),
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: content,
                      ),
                    ),
                  ),
                )
              : content,
        ),
        if (needsToggle)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              final closing = _open;
              setState(() => _open = !_open);
              if (closing) {
                // Keep the block on screen after it shrinks.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  Scrollable.ensureVisible(
                    context,
                    duration: Ptg.base,
                    curve: Curves.easeOutCubic,
                    alignment: .15,
                  );
                });
              }
            },
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text(
                _open ? 'Show less' : 'Read more',
                style: PtgText.body(14, weight: 850, color: Ptg.tealDark),
              ),
            ),
          ),
      ],
    );
  }
}
