import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// White card used across the assessment screens.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, this.title, required this.children, this.tint});
  final String? title;
  final List<Widget> children;
  final Color? tint;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: tint ?? Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Text(title!, style: PtgText.display(19, weight: 700)),
          const SizedBox(height: 8),
        ],
        ...children,
      ],
    ),
  );
}

/// A label on the left and its value on the right; both may wrap.
class PairRow extends StatelessWidget {
  const PairRow(this.left, this.right, {super.key, this.strong = false});
  final String left;
  final String right;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            left,
            style: PtgText.body(14, weight: strong ? 900 : 700),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            right,
            textAlign: TextAlign.end,
            style: PtgText.body(14, weight: strong ? 900 : 800),
          ),
        ),
      ],
    ),
  );
}
