import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Floating pill navigation: the active tab grows into a tinted pill with its
/// label (icon-only elsewhere), so the bar stays light and the current place
/// is obvious. Width animates smoothly; the icon pops on selection.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });
  final List<(IconData, String)> items;
  final int index;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 6, 14, 10 + bottom),
      child: Container(
        height: 66,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Ptg.line, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Ptg.navy.withValues(alpha: .12),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final selW = w * .36;
            final otherW = (w - selW) / (items.length - 1);
            return Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  FloatingNavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    selected: i == index,
                    width: i == index ? selW : otherW,
                    onTap: () => onTap(i),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class FloatingNavItem extends StatelessWidget {
  const FloatingNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.width,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          width: width,
          decoration: BoxDecoration(
            color: selected ? Ptg.tintTeal : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder<double>(
                key: ValueKey(selected),
                tween: Tween(begin: selected ? .78 : 1, end: 1),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                builder: (_, s, child) =>
                    Transform.scale(scale: s, child: child),
                child: Icon(
                  icon,
                  size: 25,
                  color: selected ? Ptg.tealDark : Ptg.muted,
                ),
              ),
              if (selected)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: PtgText.body(
                          13,
                          weight: 850,
                          color: Ptg.tealDark,
                        ),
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
