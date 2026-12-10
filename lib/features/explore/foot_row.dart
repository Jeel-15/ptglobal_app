import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// The small line under a room: a note on the left, the "see all" link on the
/// right. Both shrink with ellipsis, so large text never overflows.
class FootRow extends StatelessWidget {
  const FootRow({super.key, required this.note, this.onMore, this.moreLabel});
  final String note;
  final VoidCallback? onMore;
  final String? moreLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PtgText.body(
            11,
            weight: 800,
            color: Colors.white38,
          ).copyWith(letterSpacing: 1.4),
        ),
      ),
      if (onMore != null)
        Flexible(
          child: TextButton(
            onPressed: onMore,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: Text(
              '${moreLabel ?? 'More'} →'.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PtgText.body(
                11,
                weight: 900,
                color: Ptg.orange,
              ).copyWith(letterSpacing: 1.2),
            ),
          ),
        ),
    ],
  );
}
