import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

/// The small sounds Explore makes. Short, soft and quiet; never needed to use
/// the app (everything also has a visual and a haptic answer).
enum Sfx {
  /// A card settles in the middle / a chip is chosen.
  tick('tick.wav', .5),

  /// A page or card turns, a room scrolls into view.
  swish('swish.wav', .35),

  /// Something is pulled out, added, opened.
  pop('pop.wav', .55),

  /// Something is put back.
  thud('thud.wav', .6),

  /// A small reward (added to cart, liked, registered).
  chime('chime.wav', .5),

  /// A picture opens full screen.
  open('open.wav', .45);

  const Sfx(this.file, this.volume);
  final String file;
  final double volume;
}

/// Plays [Sfx]. One player per sound so a new tick never cuts a long one off.
class SoundFx {
  SoundFx();

  final _players = <Sfx, AudioPlayer>{};
  final _last = <Sfx, DateTime>{};
  bool _broken = false;

  /// The same sound is never repeated faster than this (a fast fling would
  /// otherwise sound like a buzz).
  static const gap = Duration(milliseconds: 70);

  Future<void> play(Sfx s) async {
    if (_broken) return;
    final now = DateTime.now();
    final prev = _last[s];
    if (prev != null && now.difference(prev) < gap) return;
    _last[s] = now;
    try {
      final p = await _player(s);
      await p.stop();
      await p.play(AssetSource('sounds/${s.file}'), volume: s.volume);
    } catch (e) {
      // No sound device / plugin (tests, odd phones): stay silent for good.
      _broken = true;
      if (kDebugMode) debugPrint('SoundFx off: $e');
    }
  }

  Future<AudioPlayer> _player(Sfx s) async {
    final have = _players[s];
    if (have != null) return have;
    final p = AudioPlayer();
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setPlayerMode(PlayerMode.lowLatency);
    await p.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          audioFocus: AndroidAudioFocus.none,
          usageType: AndroidUsageType.game,
          contentType: AndroidContentType.sonification,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: {AVAudioSessionOptions.mixWithOthers},
        ),
      ),
    );
    return _players[s] = p;
  }

  Future<void> dispose() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
  }
}

final soundFxProvider = Provider<SoundFx>((ref) {
  final fx = SoundFx();
  ref.onDispose(fx.dispose);
  return fx;
});

const _prefKey = 'explore_sound';

/// The person's choice: sounds on (the default) or off. Kept on the phone.
class SoundEnabled extends Notifier<bool> {
  @override
  bool build() => ref.read(prefsProvider).getBool(_prefKey) ?? true;

  void set(bool on) {
    state = on;
    ref.read(prefsProvider).setBool(_prefKey, on);
  }
}

final soundEnabledProvider = NotifierProvider<SoundEnabled, bool>(
  SoundEnabled.new,
);

/// `ref.sfx(Sfx.tick)`: plays only when sounds are on.
extension SfxRef on WidgetRef {
  void sfx(Sfx s) {
    if (read(soundEnabledProvider)) read(soundFxProvider).play(s);
  }
}
