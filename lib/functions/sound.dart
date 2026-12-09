import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

const _casino = 'kenney_casino-audio/Audio';

/// Sound effects, from `assets/sounds/`. The `_ai_generated` ones are made
/// by `tool/generate_sounds.py`; the rest are CC0 downloads. A sound with
/// several takes plays them in turn.
enum Sfx {
  click(['denielcz-immersivecontrol-button-click-sound-463065.mp3']),
  laser(['dragon-studio-tv-shutdown-386167.mp3']),
  lance(['lance_ai_generated.wav']),
  missileLaunch(['missile_launch_ai_generated.wav']),
  explosionSmall(['explosion_small_ai_generated.wav']),
  teleport(['teleport_ai_generated.wav']),
  hellfire(['hellfire_ai_generated.wav']),
  ion(['ion_ai_generated.wav']),
  flak(['flak_ai_generated.wav']),
  rail(['universfield-cinematic-swoosh-impact-454392.mp3']),
  railGlance(['rail_glance_ai_generated.wav']),
  teeth(['teeth_ai_generated.wav']),
  brandyMist(['brandy_mist_ai_generated.wav']),
  hellClock(['hell_clock_ai_generated.wav']),
  fission(['fission_ai_generated.wav']),
  broadcast(['broadcast_ai_generated.wav']),
  shieldBlock(['shield_block_ai_generated.wav']),
  shieldCharge(['shield_charge_ai_generated.wav']),
  shieldDown(['soundshelfstudio-ui-menu-slide-out-516941.mp3']),
  droneBuilt(['drone_built_ai_generated.wav']),
  repair(['repair_ai_generated.wav']),
  jammed(['jammed_ai_generated.wav']),
  outOfAmmo(['out_of_ammo_ai_generated.wav']),
  shipExplode(['ship_explode_ai_generated.wav']),
  boarded(['boarded_ai_generated.wav']),
  victory(['victory_ai_generated.wav']),

  /// The captain's own ship breaking up: the game is lost.
  shipBreaks(['universfield-powerful-cinematic-hit-454852.mp3']),

  /// The roulette wheel turning and the ball running, dropping and
  /// settling: timed to the 7 s spin.
  rouletteSpin([
    'spinopel-spinning-roulette-wheel-429832.mp3',
  ], cut: Duration(seconds: 7)),

  /// A bet placed.
  coinDrop(['dragon-studio-dropping-a-coin-478359.mp3']),

  /// Wading into the 27 pool.
  splash(['universfield-water-splash-229315.mp3']),

  /// Taking a tile at 27.
  chipsStack([
    '$_casino/chips-stack-1.ogg',
    '$_casino/chips-stack-2.ogg',
    '$_casino/chips-stack-3.ogg',
    '$_casino/chips-stack-4.ogg',
    '$_casino/chips-stack-5.ogg',
    '$_casino/chips-stack-6.ogg',
  ]),
  chipLay([
    '$_casino/chip-lay-1.ogg',
    '$_casino/chip-lay-2.ogg',
    '$_casino/chip-lay-3.ogg',
  ]),
  chipsCollide([
    '$_casino/chips-collide-1.ogg',
    '$_casino/chips-collide-2.ogg',
    '$_casino/chips-collide-3.ogg',
    '$_casino/chips-collide-4.ogg',
  ]),
  chipsHandle([
    '$_casino/chips-handle-1.ogg',
    '$_casino/chips-handle-2.ogg',
    '$_casino/chips-handle-3.ogg',
    '$_casino/chips-handle-4.ogg',
    '$_casino/chips-handle-5.ogg',
    '$_casino/chips-handle-6.ogg',
  ]),
  cardShuffle(['$_casino/card-shuffle.ogg']),

  /// A card dealt off the deck.
  cardSlide([
    '$_casino/card-slide-1.ogg',
    '$_casino/card-slide-2.ogg',
    '$_casino/card-slide-3.ogg',
    '$_casino/card-slide-4.ogg',
    '$_casino/card-slide-5.ogg',
    '$_casino/card-slide-6.ogg',
    '$_casino/card-slide-7.ogg',
    '$_casino/card-slide-8.ogg',
  ]),

  /// A card turned over on the table.
  cardPlace([
    '$_casino/card-place-1.ogg',
    '$_casino/card-place-2.ogg',
    '$_casino/card-place-3.ogg',
    '$_casino/card-place-4.ogg',
  ]),

  /// Cards swept off the table.
  cardShove([
    '$_casino/card-shove-1.ogg',
    '$_casino/card-shove-2.ogg',
    '$_casino/card-shove-3.ogg',
    '$_casino/card-shove-4.ogg',
  ]);

  const Sfx(this.files, {this.cut});

  /// Paths under `assets/sounds/`, one per take.
  final List<String> files;

  /// Where to fade the sound out and stop, if the file runs on too long.
  final Duration? cut;

  List<String> get assets => [for (final f in files) 'assets/sounds/$f'];
}

/// Plays sound effects. Loads them all once, and keeps quiet rather than
/// failing if the device has no audio.
class SoundBoard {
  SoundBoard._();
  static final instance = SoundBoard._();

  final _sources = <Sfx, List<AudioSource>>{};
  final _takes = <Sfx, int>{};
  final _lastPlayed = <Sfx, int>{};
  final _clock = Stopwatch()..start();
  Future<void>? _loading;

  /// Off for the rest of the session once the player mutes it.
  final muted = ValueNotifier(false);

  /// The same sound won't start again within this many milliseconds, so a
  /// fast-forwarded volley doesn't turn into a wall of noise.
  static const _gapMs = 45;

  /// How long a cut sound takes to fade out.
  static const _fade = Duration(milliseconds: 250);

  Future<void> init() => _loading ??= _load();

  Future<void> _load() async {
    try {
      await SoLoud.instance.init();
    } catch (e) {
      debugPrint('Sound is off: $e');
      return;
    }
    for (final sfx in Sfx.values) {
      for (final asset in sfx.assets) {
        try {
          final source = await SoLoud.instance.loadAsset(asset);
          (_sources[sfx] ??= []).add(source);
        } catch (e) {
          debugPrint('Could not load $asset: $e');
        }
      }
    }
  }

  /// Plays [sfx], panned from -1 (left) to 1 (right). Each play of a sound
  /// with several takes uses the next one.
  void play(Sfx sfx, {double volume = 1, double pan = 0}) {
    final sources = _sources[sfx];
    if (muted.value || sources == null) return;
    final now = _clock.elapsedMilliseconds;
    if (now - (_lastPlayed[sfx] ?? -_gapMs) < _gapMs) return;
    _lastPlayed[sfx] = now;
    final take = _takes[sfx] ?? 0;
    _takes[sfx] = take + 1;
    try {
      final handle = SoLoud.instance.play(
        sources[take % sources.length],
        volume: volume,
        pan: pan,
      );
      if (sfx.cut case final cut?) {
        SoLoud.instance.scheduleStop(handle, cut);
        Timer(cut - _fade, () {
          try {
            SoLoud.instance.fadeVolume(handle, 0, _fade);
          } catch (_) {
            // Already stopped.
          }
        });
      }
    } catch (e) {
      debugPrint('Could not play ${sfx.name}: $e');
    }
  }
}
