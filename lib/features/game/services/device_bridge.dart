import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/utils/device/haptics.dart';

/// Mesure du téléphone à un instant : orientation et agitation.
class MotionSample {
  const MotionSample(this.qx, this.qy, this.qz, this.qw, this.movement, this.rotation);
  final double qx, qy, qz, qw;
  final double movement; // accélération lissée, m/s²
  final int rotation; // rotation de l'écran : 0, 90, 180, 270

  DisplayTurn get turn => switch (rotation) { 90 => DisplayTurn.landscapeLeft, 270 => DisplayTurn.landscapeRight, _ => DisplayTurn.portrait };
}

/// Ce que la caméra envoie au jeu. L'affichage, lui, ne passe pas par ici.
sealed class CameraEvent {
  const CameraEvent();
}

/// Image complète (NV21, non redressée), de temps en temps.
class CameraStill extends CameraEvent {
  const CameraStill(this.bytes, this.width, this.height, this.closer, this.arrivedAt);
  final Uint8List bytes;
  final int width, height;

  /// 1 : vue entière. 2 : seulement le centre, deux fois plus détaillé.
  final int closer;

  /// Instant d'arrivée, comme [CameraFrame.arrivedAt].
  final int arrivedAt;
}

/// Miniature redressée de chaque image.
class CameraFrame extends CameraEvent {
  const CameraFrame(this.small, this.w, this.h, this.arrivedAt);
  final Float32List small;
  final int w, h;

  /// Instant d'arrivée, en microsecondes sur l'horloge de [Timeline.now].
  final int arrivedAt;
}

/// Accès au code natif Android (voir MainActivity.kt). Sans effet sur les autres plateformes.
abstract final class DeviceBridge {
  static const _device = MethodChannel('ar_war/device');
  static const _sounds = MethodChannel('ar_war/sounds');
  static const _motion = EventChannel('ar_war/motion');
  static bool get _android => !kIsWeb && Platform.isAndroid;

  static Stream<MotionSample> motion() => !_android
      ? const Stream.empty()
      : _motion.receiveBroadcastStream().map((e) {
          final v = e as List<Object?>;
          double d(int i) => (v[i]! as num).toDouble();
          return MotionSample(d(0), d(1), d(2), d(3), d(4), d(5).round());
        });

  /// Images de la caméra lues côté Android. [rotation] redresse l'image d'analyse ; [fullEvery] espace les images
  /// complètes (ms), assez détaillées pour reconnaître une personne si [people].
  static Stream<CameraEvent> frames({required int rotation, required int fullEvery, required bool people}) =>
      const EventChannel('ar_war/frames').receiveBroadcastStream({'rotation': rotation, 'fullEvery': fullEvery, 'people': people}).map((e) {
        final v = e as List<Object?>;
        return switch (v[0]) {
          'full' => CameraStill(v[1]! as Uint8List, v[2]! as int, v[3]! as int, v[4]! as int, v[5]! as int),
          _ => CameraFrame(v[1]! as Float32List, v[2]! as int, v[3]! as int, v[4]! as int),
        };
      });

  static Future<void> _call(String method, [Object? args, MethodChannel channel = _device]) async {
    if (!_android) return;
    try {
      await channel.invokeMethod<void>(method, args);
    } on PlatformException catch (_) {
    } on MissingPluginException catch (_) {}
  }

  static void vibrate(int ms, int amplitude) {
    if (Haptics.enabled) unawaited(_call('vibrate', {'ms': ms, 'amplitude': amplitude}, _sounds));
  }

  static Future<void> loadSounds(List<String> assets) => _call('load', assets, _sounds);
  static void sound(int index, double left, double right) => unawaited(_call('play', Float64List.fromList([index.toDouble(), left, right]), _sounds));
  static void loopSound(int index, double left, double right) => unawaited(_call('loop', Float64List.fromList([index.toDouble(), left, right]), _sounds));

  /// Change en cours de partie l'écart entre deux images complètes (ms).
  static void pace(int ms) => unawaited(_call('pace', ms));

  /// Envoie le centre de l'image en détail (personne éloignée) ou la vue entière.
  static void closer(bool on) => unawaited(_call('closer', on));

  /// Échauffement du téléphone selon Android : 0 normal, 1 léger, 2 modéré (il ralentit), 3 et plus : fort.
  static Future<int> heat() async {
    if (!_android) return 0;
    try {
      return await _device.invokeMethod<int>('heat') ?? 0;
    } on PlatformException catch (_) {
      return 0;
    } on MissingPluginException catch (_) {
      return 0;
    }
  }

  static Future<void> keepAwake(bool on) => _call('keepAwake', on);
  static Future<void> multicast(bool on) => _call('multicast', on);

  static Future<bool> hasGyroscope() async {
    if (!_android) return true;
    try {
      return await _device.invokeMethod<bool>('gyroscope') ?? true;
    } on PlatformException catch (_) {
      return true;
    } on MissingPluginException catch (_) {
      return true;
    }
  }

  static Future<int> displayRotation() async {
    if (!_android) return 90;
    try {
      return await _device.invokeMethod<int>('rotation') ?? 90;
    } on PlatformException catch (_) {
      return 90;
    }
  }
}
