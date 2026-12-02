import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'data/quiz_models.dart';
import 'data/quiz_repository.dart';

/// Listening passage: each play consumes one of the allowed listens on the
/// server (`POST .../passages/{id}/listen`), which answers with a short-lived
/// signed audio URL.
class AudioPassageCard extends ConsumerStatefulWidget {
  const AudioPassageCard({
    super.key,
    required this.passage,
    required this.contestUuid,
    required this.attemptUuid,
  });
  final QuizPassage passage;
  final String contestUuid;
  final String attemptUuid;

  @override
  ConsumerState<AudioPassageCard> createState() => _AudioPassageState();
}

class _AudioPassageState extends ConsumerState<AudioPassageCard> {
  AudioPlayer? _player;
  late int _used = widget.passage.listensUsed;
  bool _busy = false, _playing = false;
  String? _err;

  int? get _limit => widget.passage.listenLimit;
  bool get _exhausted => _limit != null && _used >= _limit! && !_playing;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_busy) return;
    if (_playing) {
      await _player?.stop();
      setState(() => _playing = false);
      return;
    }
    if (_exhausted) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await ref
          .read(quizRepoProvider)
          .listen(widget.contestUuid, widget.attemptUuid, widget.passage.id);
      final url = Env.media(r.url);
      if (url == null || url.isEmpty) {
        throw ApiException(
          kind: ApiErrorKind.unknown,
          message: 'Audio is not available.',
        );
      }
      final p = _player ??= AudioPlayer()
        ..onPlayerComplete.listen((_) {
          if (mounted) setState(() => _playing = false);
        });
      await p.play(UrlSource(url));
      Haptics.tap();
      if (!mounted) return;
      setState(() {
        _used = r.used;
        _playing = true;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _err =
            e.kind == ApiErrorKind.validation ||
                e.kind == ApiErrorKind.forbidden
            ? 'You have used all listens for this audio.'
            : e.friendly;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'Could not play the audio.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Ptg.tintOrange,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Pressable(
          onTap: _exhausted ? null : _toggle,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _exhausted ? Ptg.lineDark : Ptg.orange,
              shape: BoxShape.circle,
            ),
            child: _busy
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Ptg.navy,
                    ),
                  )
                : Icon(
                    _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    size: 32,
                    color: Ptg.navy,
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Listen to the audio',
                style: PtgText.display(17, weight: 700),
              ),
              Text(
                _limit == null
                    ? 'Tap play. Listens: $_used'
                    : 'Listens used: $_used of $_limit',
                style: PtgText.body(13, color: Ptg.orangeDark, weight: 800),
              ),
              if (_err != null)
                Text(
                  _err!,
                  style: PtgText.body(12.5, color: Ptg.danger, weight: 800),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
