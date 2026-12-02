import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Small heading above a group of rows.
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Text(text, style: PtgText.display(18, weight: 700)),
  );
}

/// White card holding rows, separated by hairlines.
class ProfileGroup extends StatelessWidget {
  const ProfileGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 66, color: Ptg.line),
          children[i],
        ],
      ],
    ),
  );
}

/// Icon badge, title, optional one-line summary and a trailing mark.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.tint = Ptg.tintTeal,
    this.color = Ptg.tealDark,
    this.trailing = Icons.chevron_right_rounded,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color tint;
  final Color color;
  final IconData trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () {
      Haptics.tap();
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 21, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PtgText.body(15.5, weight: 850)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PtgText.body(12.5, color: Ptg.muted, weight: 700),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(trailing, color: Ptg.muted),
        ],
      ),
    ),
  );
}

/// A row that opens in place to show label / value details.
class DetailsRow extends StatefulWidget {
  const DetailsRow({
    super.key,
    required this.icon,
    required this.title,
    required this.summary,
    required this.items,
  });
  final IconData icon;
  final String title;
  final String summary;
  final List<(String, String?)> items;

  @override
  State<DetailsRow> createState() => _DetailsRowState();
}

class _DetailsRowState extends State<DetailsRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final details = !_open ? const SizedBox(width: double.infinity) : _items();
    return Column(
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: ProfileRow(
            icon: widget.icon,
            title: widget.title,
            subtitle: _open ? null : widget.summary,
            trailing: _open
                ? Icons.expand_less_rounded
                : Icons.expand_more_rounded,
            onTap: () => setState(() => _open = !_open),
          ),
        ),
        // AnimatedSize cannot run with a zero duration, so with animations off
        // the details simply appear.
        if (still)
          details
        else
          AnimatedSize(
            duration: Ptg.base,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: details,
          ),
      ],
    );
  }

  Widget _items() => Padding(
    padding: const EdgeInsets.fromLTRB(66, 0, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in widget.items)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: PtgText.body(12, color: Ptg.muted, weight: 800),
                ),
                Text(
                  (value ?? '').isEmpty ? 'Not added' : value!,
                  style: PtgText.body(
                    15,
                    weight: 800,
                    height: 1.3,
                    color: (value ?? '').isEmpty ? Ptg.muted : Ptg.navy,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
