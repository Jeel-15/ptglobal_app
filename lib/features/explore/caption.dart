import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'foot_row.dart';
import 'fx/decode_text.dart';
import 'room.dart';

/// The title, a short line and the controls under a room.
///
/// The title and line sit in boxes of a fixed height (two lines and one
/// line), so a long title never pushes the stage up or down while you slide.
class Caption extends StatelessWidget {
  const Caption({
    super.key,
    required this.item,
    required this.index,
    required this.count,
    required this.onOpen,
    this.onPrev,
    this.onNext,
    this.onMore,
    this.moreLabel,
    this.ctaLabel,
    this.noteSuffix = '',
    this.controls,
  });
  final ExploreItem item;
  final int index;
  final int count;
  final VoidCallback onOpen;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onMore;
  final String? moreLabel;
  final String? ctaLabel;
  final String noteSuffix;

  /// Replaces the arrows and button row (same height, so nothing jumps).
  final Widget? controls;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final titleH = scaler.scale(20) * 1.3 * 2;
    final metaH = scaler.scale(11) * 1.5;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: titleH,
            child: Align(
              alignment: Alignment.center,
              child: DecodeText(
                item.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: PtgText.display(
                  20,
                  weight: 700,
                  color: Colors.white,
                ).copyWith(height: 1.15),
              ),
            ),
          ),
          SizedBox(
            height: metaH,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                item.meta.toUpperCase(),
                key: ValueKey(item.meta),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PtgText.body(
                  11,
                  weight: 800,
                  color: const Color(0xFFC9D2EC),
                ).copyWith(letterSpacing: 1.3),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (controls != null)
            SizedBox(height: 50, child: controls)
          else
            Row(
              children: [
                CircleArrow(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Previous',
                  onTap: onPrev,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PillCta(label: ctaLabel ?? item.cta, onTap: onOpen),
                ),
                const SizedBox(width: 12),
                CircleArrow(
                  icon: Icons.arrow_forward_rounded,
                  tooltip: 'Next',
                  onTap: onNext,
                ),
              ],
            ),
          const SizedBox(height: 4),
          FootRow(
            note:
                '${(index + 1).toString().padLeft(2, '0')} / ${count.toString().padLeft(2, '0')}$noteSuffix',
            onMore: onMore,
            moreLabel: moreLabel,
          ),
        ],
      ),
    );
  }
}

/// The main button: an orange pill with an arrow.
class PillCta extends StatelessWidget {
  const PillCta({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    scale: .97,
    child: Container(
      height: 50,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: Ptg.orange,
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: Ptg.orange.withValues(alpha: .35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PtgText.body(
                13.5,
                weight: 900,
                color: Ptg.navy,
              ).copyWith(letterSpacing: 1.3),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward_rounded, size: 18, color: Ptg.navy),
        ],
      ),
    ),
  );
}

/// A round outlined arrow.
class CircleArrow extends StatelessWidget {
  const CircleArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Semantics(
      button: true,
      enabled: on,
      label: tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: on ? 1 : .3,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white30),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}
