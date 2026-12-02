import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';

export '../../core/paged.dart';

/// Round back button that stays readable on any picture.
class RoundBack extends StatelessWidget {
  const RoundBack({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Material(
      color: Colors.black38,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: const Tooltip(
          message: 'Back',
          child: Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
      ),
    ),
  );
}

/// A round action (share, like) that sits on a picture.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Material(
      color: Colors.black38,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: label,
          child: Icon(icon, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Detail page: a picture at the top that folds away, and a rounded sheet of
/// content that rises over it.
class HeroScaffold extends StatelessWidget {
  const HeroScaffold({
    super.key,
    required this.hero,
    required this.children,
    this.heroHeight = 280,
    this.actions = const [],
    this.bottom,
    this.sheet = Ptg.cream,
    this.bar = Ptg.navy,
  });
  final Widget hero;
  final List<Widget> children;
  final double heroHeight;
  final List<Widget> actions;
  final Widget? bottom;
  final Color sheet;
  final Color bar;

  @override
  Widget build(BuildContext context) {
    final collapsed = kToolbarHeight + MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: sheet,
      bottomNavigationBar: bottom,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: heroHeight,
            backgroundColor: bar,
            surfaceTintColor: Colors.transparent,
            leading: const RoundBack(),
            actions: actions,
            systemOverlayStyle: SystemUiOverlayStyle.light,
            flexibleSpace: LayoutBuilder(
              builder: (context, box) {
                final t =
                    ((box.maxHeight - collapsed) / (heroHeight - collapsed))
                        .clamp(0.0, 1.0);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    hero,
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [Colors.black45, Colors.transparent],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      height: 26,
                      child: Opacity(
                        opacity: t,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: sheet,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(28),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small rounded label.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.fill, this.icon});
  final String text;
  final Color? color;
  final Color? fill;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: fill ?? Ptg.tintTeal,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color ?? Ptg.tealDark),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PtgText.body(
              12.5,
              weight: 900,
              color: color ?? Ptg.tealDark,
            ),
          ),
        ),
      ],
    ),
  );
}

/// One row of filter chips that scrolls sideways, so any number of categories
/// stays on one line.
class ChipStrip extends StatelessWidget {
  const ChipStrip({
    super.key,
    required this.labels,
    required this.selected,
    required this.onPick,
    this.onDark = false,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;
  final bool onDark;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: labels.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final on = i == selected;
        return Pressable(
          onTap: () => onPick(i),
          scale: .96,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: on
                  ? (onDark ? Colors.white : Ptg.navy)
                  : (onDark ? Colors.white12 : Colors.white),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: on
                    ? (onDark ? Colors.white : Ptg.navy)
                    : (onDark ? Colors.white24 : Ptg.line),
                width: 1.5,
              ),
            ),
            child: Text(
              labels[i],
              style: PtgText.body(
                13.5,
                weight: 800,
                color: on
                    ? (onDark ? Ptg.navy : Colors.white)
                    : (onDark ? Colors.white : Ptg.navy),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Icon, small label and a value, as one tile of a 2 x N grid.
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Ptg.line, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: Ptg.tealDark),
        const SizedBox(height: 8),
        Text(label, style: PtgText.body(12.5, color: Ptg.muted, weight: 800)),
        Text(value, style: PtgText.body(14.5, weight: 900)),
      ],
    ),
  );
}

/// Two tiles per row; a lone last tile keeps its half width.
class InfoGrid extends StatelessWidget {
  const InfoGrid({super.key, required this.tiles});
  final List<InfoTile> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < tiles.length
                      ? tiles[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Section heading used on every detail page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(
      text,
      style: PtgText.display(20, weight: 700, color: color ?? Ptg.navy),
    ),
  );
}

/// Long text folded to a few lines, with "Read more".
class ReadMore extends StatefulWidget {
  const ReadMore(this.text, {super.key, this.style, this.lines = 5});
  final String text;
  final TextStyle? style;
  final int lines;

  @override
  State<ReadMore> createState() => _ReadMoreState();
}

class _ReadMoreState extends State<ReadMore> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? PtgText.body(15.5);
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: widget.lines,
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final long = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: style,
              maxLines: _open || !long ? null : widget.lines,
              overflow: TextOverflow.fade,
            ),
            if (long)
              Pressable(
                onTap: () => setState(() => _open = !_open),
                scale: .97,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _open ? 'Show less' : 'Read more',
                    style: PtgText.body(14.5, weight: 900, color: Ptg.tealDark),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
