import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ui.dart';
import 'admin_theme.dart';

/// A white card lifted off the page: the one container of the staff app.
class AdmPanel extends StatelessWidget {
  const AdmPanel({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.divided = false,
  });
  final List<Widget> children;
  final EdgeInsets padding;

  /// A hairline between the children (rows of a list).
  final bool divided;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(Adm.radius),
      boxShadow: Adm.shadow,
    ),
    child: Material(
      color: Adm.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(Adm.radius),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (divided && i > 0) const Divider(indent: 14, endIndent: 14),
              children[i],
            ],
          ],
        ),
      ),
    ),
  );
}

/// A soft rounded square holding a navy icon.
class AdmIconTile extends StatelessWidget {
  const AdmIconTile(this.icon, {super.key, this.size = 42});
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Adm.tile,
      borderRadius: BorderRadius.circular(size * .32),
    ),
    child: Icon(icon, size: size * .52, color: Adm.navy),
  );
}

/// The navy band at the top of a page, with the back button, the title and
/// whatever belongs to the whole page.
class AdmHero extends StatelessWidget {
  const AdmHero({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.leading,
    this.child,
    this.bottom = 18,
  });
  final String? title;
  final String? subtitle;
  final List<Widget> actions;

  /// Replaces the back button.
  final Widget? leading;
  final Widget? child;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final back =
        leading ??
        (Navigator.of(context).canPop()
            ? const BackButton(color: Colors.white)
            : null);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: admOnHero,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: ColoredBox(
          color: Adm.navy,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconTheme(
                    data: const IconThemeData(color: Colors.white),
                    child: IconButtonTheme(
                      data: IconButtonThemeData(
                        style: IconButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 6, 6, 0),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            children: [
                              back ?? const SizedBox(width: 14),
                              const SizedBox(width: 4),
                              Expanded(
                                child: title == null
                                    ? const SizedBox()
                                    : Semantics(
                                        header: true,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AdmText.title(
                                                Colors.white,
                                              ).copyWith(fontSize: 21),
                                            ),
                                            if (subtitle != null)
                                              Text(
                                                subtitle!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AdmText.small(
                                                  Adm.onNavySoft,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                              ),
                              ...actions,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  ?child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slides a block up into place when the page opens, one after another.
class AdmReveal extends StatelessWidget {
  const AdmReveal({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final step = order.clamp(0, 6);
    final total = 320 + step * 60;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(step * 60 / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - v)),
          child: child,
        ),
      ),
    );
  }
}

/// A number that counts up to its value once.
class AdmCount extends StatelessWidget {
  const AdmCount(this.value, {super.key, required this.style});
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 700),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => Text('${v.round()}', style: style),
  );
}

/// A shortcut: an icon with its word under it.
class AdmAction extends StatelessWidget {
  const AdmAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Adm.radius),
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              AdmIconTile(icon, size: 52),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AdmText.label(Adm.ink),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// How the whole splits into approved, pending and rejected. Each part is also
/// written out with its number, so colour is never the only clue.
class AdmStatusBar extends StatelessWidget {
  const AdmStatusBar({super.key, required this.parts});

  /// word, count, colour
  final List<(String, int, Color)> parts;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0, (n, p) => n + p.$2);
    final shown = [
      for (final p in parts)
        if (p.$2 > 0) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: total == 0
                  ? const ColoredBox(color: Adm.neutralTint)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: (shown[i].$2 * 1000 / total).round().clamp(
                              25,
                              1000,
                            ),
                            child: ColoredBox(color: shown[i].$3),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final p in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: p.$3,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('${p.$1} ${p.$2}', style: AdmText.label(Adm.ink)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// The title above a panel.
class AdmHeading extends StatelessWidget {
  const AdmHeading(this.text, {super.key, this.top = 22, this.trailing});
  final String text;
  final double top;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: AdmText.strong()),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

enum AdmTone { ok, warn, bad, info, neutral }

/// A status word on a soft background. The word carries the meaning; the
/// colour only helps the eye.
class AdmBadge extends StatelessWidget {
  const AdmBadge(this.text, {super.key, this.tone = AdmTone.neutral});

  /// The tone of the words the server sends for a person or record.
  factory AdmBadge.of(String text) => AdmBadge(text, tone: toneOf(text));

  static AdmTone toneOf(String text) {
    final t = text.toLowerCase();
    if (t.contains('reject') || t.contains('suspend') || t.contains('block')) {
      return AdmTone.bad;
    }
    if (t.contains('pending') || t.contains('not ')) return AdmTone.warn;
    if (t == 'approved' || t == 'active' || t.contains('verified')) {
      return AdmTone.ok;
    }
    return AdmTone.neutral;
  }

  final String text;
  final AdmTone tone;

  /// Background and text of a tone.
  static (Color, Color) colors(AdmTone tone) => switch (tone) {
    AdmTone.ok => (Adm.okTint, Adm.ok),
    AdmTone.warn => (Adm.warnTint, Adm.warn),
    AdmTone.bad => (Adm.badTint, Adm.bad),
    AdmTone.info => (Adm.infoTint, Adm.info),
    AdmTone.neutral => (Adm.neutralTint, Adm.muted),
  };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tone != AdmTone.neutral) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(child: Text(text, style: AdmText.label(fg))),
        ],
      ),
    );
  }
}

/// Photo, or the person's initials.
class AdmAvatar extends StatelessWidget {
  const AdmAvatar(
    this.name, {
    super.key,
    this.url,
    this.size = 44,
    this.ring = false,
  });
  final String name;
  final String? url;
  final double size;

  /// A white edge, for avatars on the coloured band.
  final bool ring;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final letters = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Adm.tile, shape: BoxShape.circle),
      child: Text(
        initials(name),
        textScaler: TextScaler.noScaling,
        style: AdmText.strong(Adm.navy).copyWith(fontSize: size * .36),
      ),
    );
    final face = url == null
        ? letters
        : NetImage(
            url,
            width: size,
            height: size,
            radius: size / 2,
            fallback: letters,
          );
    return ExcludeSemantics(
      child: ring
          ? Container(
              padding: const EdgeInsets.all(2.5),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: face,
            )
          : face,
    );
  }
}

/// One tappable line: leading, title, second line, and what is on the right.
class AdmRow extends StatelessWidget {
  const AdmRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.icon,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.danger = false,
    this.chevron,
    this.showChevron = true,
    this.footer,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool danger;

  /// The icon at the end; by default a chevron when the row can be tapped.
  final IconData? chevron;
  final bool showChevron;

  /// Anything under the text, e.g. small badges.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final color = danger ? Adm.bad : Adm.ink;
    final end = !showChevron
        ? null
        : chevron ?? (onTap == null ? null : Icons.chevron_right_rounded);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      highlightColor: Adm.neutralTint,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              if (leading == null && icon != null) ...[
                AdmIconTile(icon!, size: 40),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AdmText.strong(color)),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(subtitle!, style: AdmText.small()),
                    if (footer != null) ...[const SizedBox(height: 5), footer!],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              if (end != null) ...[
                const SizedBox(width: 6),
                Icon(end, size: 20, color: Adm.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A saved value with its icon.
class AdmDetail extends StatelessWidget {
  const AdmDetail({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          AdmIconTile(icon, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AdmText.label()),
                Text(value.isEmpty ? '—' : value, style: AdmText.strong()),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The bar at the bottom that holds a screen's main buttons, always in reach.
class AdmBottomBar extends StatelessWidget {
  const AdmBottomBar({super.key, required this.child, this.note});
  final Widget child;

  /// An error that belongs to the buttons below it.
  final String? note;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Adm.surface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      boxShadow: [
        BoxShadow(
          color: Color(0x17142150),
          blurRadius: 20,
          offset: Offset(0, -4),
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          10 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    note!,
                    textAlign: TextAlign.center,
                    style: AdmText.small(Adm.bad),
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    ),
  );
}

/// The main button, with a spinner while the server is working.
class AdmButton extends StatelessWidget {
  const AdmButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    // While busy it stays navy, so the spinner is seen.
    style: busy
        ? FilledButton.styleFrom(disabledBackgroundColor: Adm.navy)
        : null,
    child: busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
  );
}

/// Pill tabs with a count in each, scrolling sideways when they do not fit.
class AdmTabs extends StatelessWidget {
  const AdmTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onPick,
  });

  /// key, word, count, what the count means. A count below 0 means "not
  /// known yet" (the list has not loaded): the tab shows no number.
  final List<(String, String, int, AdmTone)> tabs;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _tab(i),
        ],
      ],
    ),
  );

  Widget _tab(int i) {
    final (key, word, count, tone) = tabs[i];
    final on = i == selected;
    final (bg, fg) = AdmBadge.colors(tone);
    return Semantics(
      key: ValueKey('tab-$key'),
      selected: on,
      button: true,
      label: count < 0 ? word : '$word, $count',
      excludeSemantics: true,
      onTap: () => onPick(i),
      child: GestureDetector(
        onTap: on ? null : () => onPick(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 40),
          padding: EdgeInsets.fromLTRB(14, 6, count < 0 ? 14 : 7, 6),
          decoration: BoxDecoration(
            color: on ? Adm.navy : Adm.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? Adm.navy : Adm.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(word, style: AdmText.strong(on ? Colors.white : Adm.ink)),
              if (count >= 0) const SizedBox(width: 8),
              if (count >= 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 26),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('$count', style: AdmText.label(fg)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A text box of a form: label above, the keyboard goes to the next one.
class AdmInput extends StatefulWidget {
  const AdmInput({
    super.key,
    required this.label,
    required this.controller,
    this.errorText,
    this.hint,
    this.helper,
    this.keyboard,
    this.action = TextInputAction.next,
    this.digits,
    this.obscure = false,
    this.enabled = true,
    this.lines = 1,
    this.capitalization = TextCapitalization.none,
    this.autofill,
    this.onSubmitted,
    this.onChanged,
  });
  final String label;
  final TextEditingController controller;
  final String? errorText;
  final String? hint;
  final String? helper;
  final TextInputType? keyboard;
  final TextInputAction action;

  /// Keep only digits, up to this many.
  final int? digits;
  final bool obscure;
  final bool enabled;
  final int lines;
  final TextCapitalization capitalization;
  final Iterable<String>? autofill;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<AdmInput> createState() => _AdmInputState();
}

class _AdmInputState extends State<AdmInput> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final multi = widget.lines > 1;
    return AdmLabelled(
      label: widget.label,
      child: TextField(
        controller: widget.controller,
        enabled: widget.enabled,
        obscureText: widget.obscure && !_show,
        keyboardType: multi
            ? TextInputType.multiline
            : widget.digits != null
            ? TextInputType.number
            : widget.keyboard,
        textInputAction: multi ? TextInputAction.newline : widget.action,
        textCapitalization: widget.capitalization,
        autofillHints: widget.autofill,
        autocorrect:
            !widget.obscure && widget.keyboard != TextInputType.emailAddress,
        enableSuggestions: !widget.obscure,
        minLines: widget.lines,
        maxLines: multi ? 6 : 1,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        inputFormatters: widget.digits == null
            ? null
            : [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.digits),
              ],
        style: AdmText.body(widget.enabled ? Adm.ink : Adm.muted),
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: widget.errorText,
          helperText: widget.helper,
          helperMaxLines: 3,
          fillColor: widget.enabled ? Adm.surface : Adm.neutralTint,
          suffixIcon: widget.obscure
              ? IconButton(
                  tooltip: _show ? 'Hide password' : 'Show password',
                  icon: Icon(
                    _show
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _show = !_show),
                )
              : null,
        ),
      ),
    );
  }
}

/// A label over whatever is typed or picked.
class AdmLabelled extends StatelessWidget {
  const AdmLabelled({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AdmText.label(Adm.ink)),
        const SizedBox(height: 5),
        child,
      ],
    ),
  );
}

/// A box that opens a list to choose from.
class AdmSelect extends StatelessWidget {
  const AdmSelect({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
    this.waiting = 'Select the field above first',
    this.icon = Icons.expand_more_rounded,
  });
  final String label;

  /// Null while nothing is chosen.
  final String? value;

  /// Null while it cannot be opened yet.
  final VoidCallback? onTap;
  final String? errorText;
  final String waiting;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final text = value ?? (onTap == null ? waiting : 'Select');
    return AdmLabelled(
      label: label,
      child: Semantics(
        button: onTap != null,
        label: '$label, $text',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Adm.radiusSmall),
          child: InputDecorator(
            decoration: InputDecoration(
              enabled: onTap != null,
              errorText: errorText,
              fillColor: onTap == null ? Adm.neutralTint : Adm.surface,
              suffixIcon: Icon(icon, size: 22, color: Adm.muted),
            ),
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AdmText.body(value == null ? Adm.muted : Adm.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grey bars while a list or page loads.
class AdmLoading extends StatelessWidget {
  const AdmLoading({super.key, this.rows = 5});
  final int rows;

  @override
  Widget build(BuildContext context) => Shimmer(
    child: Column(
      children: [
        for (var i = 0; i < rows; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Skel(h: 62, r: Adm.radius),
          ),
      ],
    ),
  );
}
