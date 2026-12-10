import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:url_launcher/url_launcher.dart';

import 'network/api_exception.dart';
import 'pip.dart';
import 'theme.dart';
import 'widgets.dart';

/// Shimmering placeholder block. One shared ticker per [Shimmer] ancestor,
/// so a screen of 10 skeleton cards still runs a single animation.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  // Created in initState: a lazy field would first be touched in dispose when
  // animations are disabled, and creating a ticker there throws.
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Opacity(opacity: .7, child: widget.child);
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(-1.6 + _c.value * 3.2, 0),
          end: Alignment(-.6 + _c.value * 3.2, 0),
          colors: const [
            Color(0xFFEDEFF6),
            Color(0xFFF8F9FC),
            Color(0xFFEDEFF6),
          ],
        ).createShader(r),
        child: child,
      ),
    );
  }
}

class Skel extends StatelessWidget {
  const Skel({super.key, this.w, this.h = 14, this.r = 10});
  final double? w;
  final double h;
  final double r;

  @override
  Widget build(BuildContext context) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: Ptg.tintNavy,
      borderRadius: BorderRadius.circular(r),
    ),
  );
}

/// Network image with disk cache, decode-size cap (keeps memory flat in long
/// lists) and a soft placeholder.
class NetImage extends StatelessWidget {
  const NetImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.fallback,
  });
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final ph = fallback ?? Container(color: Ptg.tintNavy);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    Widget w = url == null
        ? ph
        : CachedNetworkImage(
            imageUrl: url!,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: width != null && width!.isFinite
                ? (width! * dpr).round()
                : (600 * dpr / 2).round(),
            fadeInDuration: Ptg.fast,
            placeholder: (_, _) => ph,
            errorWidget: (_, _, _) => ph,
          );
    if (radius > 0) {
      w = ClipRRect(borderRadius: BorderRadius.circular(radius), child: w);
    }
    return w;
  }
}

/// Full-area message with Pip: errors, empty lists, offline.
class StateMessage extends StatefulWidget {
  const StateMessage({
    super.key,
    required this.title,
    required this.body,
    this.mood = PipMood.sad,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  factory StateMessage.error(
    ApiException e, {
    VoidCallback? onRetry,
    bool compact = false,
  }) {
    // The role was changed on the website: trying again cannot help, and the
    // session has already asked for the new permissions.
    if (e.kind == ApiErrorKind.forbidden) {
      return StateMessage(
        title: 'Your access has changed',
        body:
            'Your role no longer allows this page. Go back: the menu now shows what you can open.',
        mood: PipMood.thinking,
        compact: compact,
      );
    }
    return StateMessage(
      title: e.isOffline ? "You're offline" : 'Something went wrong',
      body: e.friendly,
      mood: e.isOffline ? PipMood.sad : PipMood.thinking,
      actionLabel: 'Try again',
      onAction: onRetry,
      compact: compact,
    );
  }

  final String title;
  final String body;
  final PipMood mood;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  State<StateMessage> createState() => _StateMessageState();
}

class _StateMessageState extends State<StateMessage> {
  late final _pip = PipController()..mood = widget.mood;

  @override
  void dispose() {
    _pip.dispose();
    super.dispose();
  }

  /// The staff app's version: words and a button, no mascot.
  Widget _plain(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFEDF0F6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.onAction != null
                  ? Icons.cloud_off_rounded
                  : Icons.search_off_rounded,
              size: 34,
              color: Ptg.navy,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: PtgText.body(16, weight: 800),
          ),
          const SizedBox(height: 4),
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: PtgText.body(14, color: Ptg.muted),
          ),
          if (widget.onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: widget.onAction,
              child: Text(widget.actionLabel ?? 'Retry'),
            ),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      PlainUi.of(context) ? _plain(context) : _playful(context);

  Widget _playful(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Pip(controller: _pip, size: widget.compact ? 110 : 150),
          const SizedBox(height: 10),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: PtgText.display(22, weight: 700),
          ),
          const SizedBox(height: 6),
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: PtgText.body(15, color: Ptg.muted),
          ),
          if (widget.onAction != null) ...[
            const SizedBox(height: 18),
            SizedBox(
              width: 200,
              child: ChunkyButton(
                label: widget.actionLabel ?? 'Retry',
                height: 50,
                onPressed: widget.onAction,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Thin banner: "showing saved data" when a refresh failed.
class StaleBanner extends StatelessWidget {
  const StaleBanner({super.key, required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Ptg.tintOrange,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, size: 18, color: Ptg.orangeDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: PtgText.body(13, weight: 700, color: Ptg.orangeDark),
          ),
        ),
        if (onRetry != null)
          GestureDetector(
            onTap: onRetry,
            child: Text(
              'Retry',
              style: PtgText.body(13, weight: 800, color: Ptg.navy),
            ),
          ),
      ],
    ),
  );
}

/// Dependency-light renderer for the CMS HTML the API returns: p, br, h1-h4,
/// strong/b, em/i, ul/ol/li (bullets), a (tappable), entities. Anything else
/// degrades to plain text.
class HtmlLite extends StatefulWidget {
  const HtmlLite(this.html, {super.key, this.size = 15.5});
  final String html;
  final double size;

  @override
  State<HtmlLite> createState() => _HtmlLiteState();
}

class _HtmlLiteState extends State<HtmlLite> {
  static final _tag = RegExp(r'<(/?)(\w+)([^>]*)>');
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  static String _decode(String s) => s
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&rsquo;', '’')
      .replaceAll('&lsquo;', '‘')
      .replaceAll('&ndash;', '–')
      .replaceAll('&mdash;', '—');

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final size = widget.size;
    final base = PtgText.body(size, weight: 600, height: 1.6);
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    var bold = 0, italic = 0, heading = 0;
    String? href;
    var inLi = false;

    void flush({bool bullet = false}) {
      if (spans.isEmpty) return;
      final isHead = heading > 0;
      final text = Text.rich(
        TextSpan(children: spans),
        style: isHead
            ? PtgText.display(size + 3, weight: 650, height: 1.25)
            : base,
      );
      blocks.add(
        Padding(
          padding: EdgeInsets.only(
            bottom: bullet ? 6 : 12,
            top: isHead ? 6 : 0,
          ),
          child: bullet
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        top: 10,
                        right: 10,
                        left: 4,
                      ),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Ptg.teal,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Expanded(child: text),
                  ],
                )
              : text,
        ),
      );
      spans = [];
    }

    TextStyle style() => TextStyle(
      fontVariations: [FontVariation('wght', bold > 0 ? 850 : 600)],
      fontStyle: italic > 0 ? FontStyle.italic : FontStyle.normal,
      color: href != null ? Ptg.tealDark : null,
      decoration: href != null ? TextDecoration.underline : null,
    );

    void addText(String t) {
      if (t.trim().isEmpty && spans.isEmpty) return;
      final h = href;
      TapGestureRecognizer? rec;
      if (h != null) {
        rec = TapGestureRecognizer()
          ..onTap = () {
            final u = Uri.tryParse(h);
            if (u != null) launchUrl(u, mode: LaunchMode.externalApplication);
          };
        _recognizers.add(rec);
      }
      spans.add(TextSpan(text: t, style: style(), recognizer: rec));
    }

    var i = 0;
    for (final m in _tag.allMatches(widget.html)) {
      if (m.start > i) addText(_decode(widget.html.substring(i, m.start)));
      i = m.end;
      final closing = m.group(1) == '/';
      final name = m.group(2)!.toLowerCase();
      switch (name) {
        case 'strong' || 'b':
          bold += closing ? -1 : 1;
        case 'em' || 'i':
          italic += closing ? -1 : 1;
        case 'a':
          if (closing) {
            href = null;
          } else {
            href = RegExp(
              r'href="([^"]*)"',
            ).firstMatch(m.group(3) ?? '')?.group(1);
          }
        case 'br':
          spans.add(const TextSpan(text: '\n'));
        case 'li':
          if (closing) {
            flush(bullet: true);
            inLi = false;
          } else {
            flush();
            inLi = true;
          }
        case 'h1' || 'h2' || 'h3' || 'h4':
          flush(bullet: inLi);
          heading += closing ? -1 : 1;
        case 'p' || 'div' || 'ul' || 'ol':
          flush(bullet: inLi);
      }
    }
    if (i < widget.html.length) addText(_decode(widget.html.substring(i)));
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}
