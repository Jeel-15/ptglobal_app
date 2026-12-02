import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/config/env.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// The page a question video plays in: the same choice the website's player
/// makes (YouTube / Vimeo embed, otherwise a plain video tag).
String questionVideoPage(String src) {
  final yt = RegExp(
    r'(?:youtube\.com/watch\?v=|youtu\.be/|youtube\.com/embed/)([\w-]{6,})',
  ).firstMatch(src);
  final vimeo = RegExp(r'vimeo\.com/(\d+)').firstMatch(src);
  const box =
      'style="position:absolute;inset:0;width:100%;height:100%;border:0"';
  final attr = const HtmlEscape(HtmlEscapeMode.attribute).convert(src);
  final inner = yt != null
      ? '<iframe $box src="https://www.youtube.com/embed/${yt[1]}?playsinline=1&rel=0" '
            'allow="encrypted-media; picture-in-picture"></iframe>'
      : vimeo != null
      ? '<iframe $box src="https://player.vimeo.com/video/${vimeo[1]}?playsinline=1"></iframe>'
      : '<video $box controls playsinline preload="metadata" src="$attr"></video>';
  return '<html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>'
      '<body style="margin:0;background:#000">$inner</body></html>';
}

class QuestionVideo extends StatefulWidget {
  const QuestionVideo({super.key, required this.src});
  final String src;

  @override
  State<QuestionVideo> createState() => _QuestionVideoState();
}

class _QuestionVideoState extends State<QuestionVideo> {
  late final WebViewController _c = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.black)
    // Only the player itself: a tap on a logo must not leave the exam.
    ..setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (r) =>
            r.isMainFrame &&
                r.url.startsWith('http') &&
                !r.url.startsWith(_origin)
            ? NavigationDecision.prevent
            : NavigationDecision.navigate,
      ),
    )
    ..loadHtmlString(
      questionVideoPage(Env.media(widget.src) ?? widget.src),
      baseUrl: _origin,
    );

  static const _origin = 'https://www.ptglobaledu.com';

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: WebViewWidget(controller: _c),
    ),
  );
}

class QuestionAudio extends StatefulWidget {
  const QuestionAudio({super.key, required this.src});
  final String src;

  @override
  State<QuestionAudio> createState() => _QuestionAudioState();
}

class _QuestionAudioState extends State<QuestionAudio> {
  AudioPlayer? _player;
  bool _playing = false, _failed = false;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      final p = _player ??= AudioPlayer()
        ..onPlayerComplete.listen((_) {
          if (mounted) setState(() => _playing = false);
        });
      if (_playing) {
        await p.pause();
      } else if (p.state == PlayerState.paused) {
        await p.resume();
      } else {
        await p.play(UrlSource(Env.media(widget.src) ?? widget.src));
      }
      if (mounted) {
        setState(() {
          _playing = !_playing;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ChunkyButton.secondary(
        label: _playing ? 'Pause audio' : 'Play audio',
        icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        height: 48,
        onPressed: _toggle,
      ),
      if (_failed)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Could not play this audio. Check your connection and try again.',
            style: PtgText.body(13, color: Ptg.danger, weight: 800),
          ),
        ),
    ],
  );
}
