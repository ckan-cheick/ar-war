import 'dart:async';
import 'dart:math' as math;

import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Tous les sons du jeu. Tous synthétisés pour AR WAR (voir tool/assets_src/sfx.py).
enum Sfx {
  pistol0, pistol1, pistol2, rifle0, rifle1, rifle2, sniper0, dry, magOut, magIn, slide, bolt, hit, headshot, kill, hurt, heartbeat,
  impact0, impact1, impact2, shell, explosion, pin, droneFire, droneDown, droneLoop, whizz, pickup, tap, confirm, tick, go, victory, defeat, levelup,
  shotgun0, smg0, smg1, smg2, pump, blind, hiss, jam, alarm, jet, vision, reward;

  String get path => 'audio/${name.replaceAllMapped(RegExp('[A-Z]|[0-9]'), (m) => '_${m[0]!.toLowerCase()}')}.wav';

  /// Nombre de lectures superposées (hors Android, où le système s'en charge).
  int get voices => switch (this) { rifle0 || rifle1 || rifle2 || smg0 || smg1 || smg2 || pistol0 || pistol1 || pistol2 || hit || droneFire || shell => 3, impact0 || impact1 || impact2 || explosion || headshot || droneDown || whizz || hurt => 2, _ => 1 };
}

/// Sons du jeu. Sous Android, un lecteur natif reçoit un seul message par son (voir Sounds.kt) ; ailleurs, des lecteurs
/// préparés à l'avance.
class SoundBoard {
  SoundBoard._();
  static final SoundBoard instance = SoundBoard._();
  static bool get _native => defaultTargetPlatform == TargetPlatform.android && !kIsWeb;

  double volume = 1;

  /// Coupe tout le son (tests automatiques).
  bool silent = false;
  bool _ready = false, _loading = false, broken = false;
  final _pools = <Sfx, List<AudioPlayer>>{};
  final _next = <Sfx, int>{};
  final _rng = math.Random();
  AudioPlayer? _music, _rotor;
  double _rotorLeft = 0, _rotorRight = 0;

  /// Sans suivi de position : par défaut, chaque lecteur la demande à CHAQUE image et ne s'arrête jamais pour un son
  /// court. Quelques secondes de tir suffisaient à saturer le téléphone.
  static AudioPlayer _player() => AudioPlayer()..positionUpdater = null;

  Future<void> load() async {
    if (_ready || _loading || silent) return;
    _loading = true;
    try {
      await AudioPlayer.global.setAudioContext(AudioContext(
        android: const AudioContextAndroid(contentType: AndroidContentType.sonification, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
      ));
      if (_native) {
        await DeviceBridge.loadSounds([for (final s in Sfx.values) 'assets/${s.path}']);
      } else {
        for (final s in Sfx.values) {
          final list = [for (var i = 0; i < s.voices; i++) _player()];
          for (final p in list) {
            await p.setReleaseMode(ReleaseMode.stop);
            await p.setSource(AssetSource(s.path));
          }
          _pools[s] = list;
        }
      }
      _ready = true;
    } catch (e) {
      broken = true;
      debugPrint('Audio indisponible : $e');
    } finally {
      _loading = false;
    }
  }

  /// Volume à gauche et à droite pour un son venant de [pan] (-1 gauche … 1 droite).
  static (double, double) _sides(double v, double pan) => (v * (1 - pan.clamp(0.0, 1.0)), v * (1 + pan.clamp(-1.0, 0.0)));

  void play(Sfx s, {double gain = 1, double pan = 0}) {
    if (!_ready || volume <= 0) return;
    final v = (gain * volume).clamp(0.0, 1.0);
    if (_native) {
      final (left, right) = _sides(v, pan);
      DeviceBridge.sound(s.index, left, right);
      return;
    }
    final pool = _pools[s]!, i = _next[s] ?? 0;
    _next[s] = (i + 1) % pool.length;
    unawaited(_start(pool[i], v, pan));
  }

  Future<void> _start(AudioPlayer p, double v, double pan) async {
    try {
      await p.stop();
      await p.setVolume(v);
      if (pan.abs() > .05) await p.setBalance(pan.clamp(-1.0, 1.0));
      await p.resume();
    } catch (_) {
      // Un son manqué ne doit jamais bloquer la partie.
    }
  }

  void playOneOf(List<Sfx> s, {double gain = 1, double pan = 0}) => play(s[_rng.nextInt(s.length)], gain: gain, pan: pan);

  Future<void> music(bool on) async {
    if (silent) return;
    try {
      if (!on) {
        await _music?.stop();
        return;
      }
      _music ??= _player();
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.play(AssetSource('audio/menu.ogg'), volume: .45 * volume);
    } catch (e) {
      debugPrint('Musique : $e');
    }
  }

  /// Bourdonnement des drones : volume et position selon le plus proche.
  void rotor(double level, double pan) {
    if (!_ready) return;
    final (left, right) = level <= .01 ? (0.0, 0.0) : _sides((level * volume).clamp(0.0, 1.0), pan);
    // Un écart inaudible ne vaut pas un message.
    if ((left - _rotorLeft).abs() + (right - _rotorRight).abs() < .03 && (left + right > 0 || _rotorLeft + _rotorRight == 0)) return;
    _rotorLeft = left;
    _rotorRight = right;
    if (_native) {
      DeviceBridge.loopSound(Sfx.droneLoop.index, left, right);
    } else {
      unawaited(_updateRotor(math.max(left, right), pan));
    }
  }

  Future<void> _updateRotor(double v, double pan) async {
    try {
      if (v == 0) {
        await _rotor?.pause();
        return;
      }
      if (_rotor == null) {
        _rotor = _player();
        await _rotor!.setReleaseMode(ReleaseMode.loop);
        await _rotor!.setSource(AssetSource(Sfx.droneLoop.path));
      }
      await _rotor!.setVolume(v);
      await _rotor!.setBalance(pan.clamp(-1.0, 1.0));
      if (_rotor!.state != PlayerState.playing) await _rotor!.resume();
    } catch (_) {}
  }
}
