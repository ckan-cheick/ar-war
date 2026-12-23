import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/clothes_signature.dart';
import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:camera/camera.dart';
import 'package:camera_android_camerax/camera_android_camerax.dart';
// Pour libérer les flux inutiles, on passe par une classe interne du module (version figée dans pubspec).
// ignore: implementation_imports
import 'package:camera_android_camerax/src/camerax_library.dart' show ProcessCameraProvider;
import 'package:camera_platform_interface/camera_platform_interface.dart' show CameraPlatform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

enum CameraState { starting, live, denied, unavailable }

/// Corps détecté dans une image : points en pixels de l'image redressée.
class BodyFrame {
  const BodyFrame(this.points, this.imageSize, this.signature, {this.closer = 1});

  /// Détail de l'image analysée : 2 si elle ne montre que le centre de la vue.
  final int closer;
  final Map<int, Offset> points;
  final Size imageSize;
  final List<double>? signature;

  /// Vers les coordonnées d'écran du jeu (centre = 0, unité = hauteur) pour un aperçu en mode « cover ».
  Map<int, Offset> toScreen(double screenAspect, double digitalZoom) {
    final k = math.max(screenAspect / imageSize.width, 1 / imageSize.height) * digitalZoom / closer;
    final c = Offset(imageSize.width / 2, imageSize.height / 2);
    return {for (final e in points.entries) e.key: (e.value - c) * k};
  }
}

/// Image brute de la caméra : le plan de luminance vient en premier (NV21).
class LumaFrame {
  const LumaFrame(this.bytes, this.width, this.height, this.stride, this.rotation, [this.closer = 1]);
  final Uint8List bytes;
  final int width, height, stride, rotation, closer;
}

/// Caméra arrière + détection de personne sur l'appareil (ML Kit, hors ligne) + mesure de la lumière ambiante.
/// Les images restent en mémoire vive : rien n'est enregistré ni envoyé.
class BodyCamera {
  final state = ValueNotifier(CameraState.starting);
  CameraController? controller;

  /// Lumière de la scène, lissée : l'arme prend la luminosité et la teinte de la pièce.
  double light = .5, tintR = 1, tintB = 1;

  /// Pour le journal : images analysées, personnes trouvées, dont en vue rapprochée.
  int analysed = 0, found = 0, foundCloser = 0;

  /// Arrivée de l'image en cours d'analyse (µs, horloge de Timeline.now). 0 si inconnue.
  int capturedAt = 0;

  void Function(BodyFrame? frame)? onBody;

  /// Appelé juste avant l'analyse d'une image.
  VoidCallback? onCapture;

  /// Reçoit chaque image, avant la détection de personne.
  void Function(CameraFrame frame)? onFrame;
  StreamSubscription<CameraEvent>? _frames;

  LumaFrame? _last;

  PoseDetector? _detector;
  bool _busy = false, _closed = false, _detect = false, _far = false, _closer = false;

  /// Temps depuis la dernière recherche de personne, et depuis la dernière personne trouvée.
  final _searched = Stopwatch(), _found = Stopwatch();
  int _rotation = 0, _failures = 0;
  double _minZoom = 1, _maxZoom = 1, _zoom = 1;

  double get zoom => _zoom;

  /// Téléphone chaud ou à la peine : on analyse moins d'images pour garder un affichage fluide.
  bool _calm = false;
  set calm(bool v) {
    if (v == _calm) return;
    _calm = v;
    DeviceBridge.pace(_detect ? (v ? 140 : 100) : (v ? 500 : 250));
  }

  /// [farPeople] : chercher aussi les personnes éloignées, dans le centre agrandi de l'image.
  Future<void> start({required bool detectPeople, bool sharp = false, bool farPeople = false}) async {
    _detect = detectPeople;
    _far = farPeople;
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
      state.value = CameraState.unavailable;
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('none', 'Aucune caméra');
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      final c = CameraController(back, sharp ? ResolutionPreset.veryHigh : ResolutionPreset.high,
          enableAudio: false, fps: 30, imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888);
      await c.initialize();
      if (_closed) {
        await c.dispose();
        return;
      }
      controller = c;
      final display = await DeviceBridge.displayRotation();
      // Doit valoir la même orientation que celle calculée par le plugin (0/90 = gauche, 180/270 = droite) :
      // sinon ses deux rotations ne s'annulent plus et l'image s'affiche de travers.
      await _safe(() => c.lockCaptureOrientation(display < 180 ? DeviceOrientation.landscapeLeft : DeviceOrientation.landscapeRight));
      _rotation = (back.sensorOrientation - display + 360) % 360;
      await _safe(() async {
        _minZoom = await c.getMinZoomLevel();
        _maxZoom = await c.getMaxZoomLevel();
      });
      await _safe(() => c.setFlashMode(FlashMode.off));
      if (_closed) return;
      if (_detect) _detector = PoseDetector(options: PoseDetectorOptions(model: PoseDetectionModel.base, mode: PoseDetectionMode.stream));
      state.value = CameraState.live;
      if (Platform.isAndroid) {
        await _safe(_freeStreams);
        if (_closed) return;
        _frames = DeviceBridge.frames(rotation: _rotation, fullEvery: _detect ? 100 : 250, people: _detect).listen(_onEvent, onError: (Object e) => debugPrint('Images : $e'));
      } else {
        await _safe(() => c.startImageStream((i) => unawaited(_detectIn(i.planes.first.bytes, i.width, i.height, i.planes.first.bytesPerRow))));
      }
    } on CameraException catch (e) {
      debugPrint('Caméra : ${e.code} ${e.description}');
      if (!_closed) state.value = e.code.toLowerCase().contains('denied') || e.code.toLowerCase().contains('permission') ? CameraState.denied : CameraState.unavailable;
    } catch (e) {
      debugPrint('Caméra : $e');
      if (!_closed) state.value = CameraState.unavailable;
    }
  }

  /// Le module réserve d'office un flux photo et un flux d'analyse en pleine définition. [DeviceBridge.frames] ouvre
  /// le sien, tout petit.
  Future<void> _freeStreams() async {
    final x = CameraPlatform.instance;
    if (x is! AndroidCameraCameraX) return;
    final provider = await ProcessCameraProvider.getInstance();
    // ignore: invalid_use_of_visible_for_testing_member
    await provider.unbind([?x.imageAnalysis, ?x.imageCapture]);
  }

  Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('Caméra (option ignorée) : $e');
    }
  }

  /// Zoom optique / capteur. Renvoie le grossissement réellement obtenu.
  double setZoom(double z) {
    final c = controller;
    if (c == null) return 1;
    final next = z.clamp(math.max(1.0, _minZoom), math.max(1.0, _maxZoom)).toDouble();
    if ((next - _zoom).abs() > .01) {
      _zoom = next;
      unawaited(_safe(() => c.setZoomLevel(next)));
    }
    return _zoom;
  }

  void _onEvent(CameraEvent e) {
    if (_closed) return;
    switch (e) {
      case CameraFrame():
        onFrame?.call(e);
      case CameraStill(:final bytes, :final width, :final height, :final closer, :final arrivedAt):
        _measureLight(bytes, width, height, width);
        _last = LumaFrame(bytes, width, height, width, _rotation, closer);
        unawaited(_detectIn(bytes, width, height, width, closer: closer, arrivedAt: arrivedAt));
    }
  }

  Future<void> _detectIn(Uint8List bytes, int width, int height, int stride, {int closer = 1, int arrivedAt = 0}) async {
    final detector = _detector;
    if (_closed || _busy || detector == null) return;
    // Personne en vue : chercher moins souvent laisse le processeur à l'affichage.
    final near = _found.isRunning && _found.elapsedMilliseconds < 1500;
    if (!near && _searched.isRunning && _searched.elapsedMilliseconds < (_calm ? 260 : 180)) return;
    _searched
      ..reset()
      ..start();
    _busy = true;
    capturedAt = arrivedAt;
    onCapture?.call();
    try {
      final poses = await detector.processImage(InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(width.toDouble(), height.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(_rotation) ?? InputImageRotation.rotation0deg,
          format: Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888,
          bytesPerRow: stride,
        ),
      ));
      analysed++;
      _failures = 0;
      final body = poses.isEmpty ? null : _frame(poses.first, bytes, width, height, stride, closer);
      if (body != null) {
        found++;
        if (closer > 1) foundCloser++;
        _found
          ..reset()
          ..start();
      }
      _choose(body, closer);
      if (!_closed) onBody?.call(body);
    } catch (e) {
      // Une image illisible n'arrête pas la partie ; on n'écrit le problème qu'une fois.
      if (_failures++ == 0) debugPrint('Détection : $e');
    } finally {
      _busy = false;
    }
  }

  /// Vue de la prochaine analyse. Personne : une fois la vue entière, une fois le centre en détail. Quelqu'un : la vue
  /// où il est assez grand sans déborder.
  void _choose(BodyFrame? f, int closer) {
    if (!_far) return;
    final next = nextCloser(f, closer);
    if (next == _closer) return;
    _closer = next;
    DeviceBridge.closer(next);
  }

  @visibleForTesting
  static bool nextCloser(BodyFrame? f, int closer) {
    final now = closer > 1;
    if (f == null) return !now;
    final p = f.points, h = f.imageSize.height, w = f.imageSize.width;
    final a = p[Joint.leftShoulder]!, b = p[Joint.rightShoulder]!, lh = p[Joint.leftHip], rh = p[Joint.rightHip];
    final chest = (a + b) / 2 - Offset(w / 2, h / 2);
    final torso = math.max((a - b).distance * 1.3, lh == null || rh == null ? 0.0 : ((lh + rh) / 2 - (a + b) / 2).distance) / h;
    if (now) return torso < .42 && chest.dx.abs() < w * .40 && chest.dy.abs() < h * .42;
    return torso < .15 && chest.dx.abs() < w * .17 && chest.dy.abs() < h * .17;
  }

  BodyFrame? _frame(Pose pose, Uint8List bytes, int width, int height, int stride, int closer) {
    final pts = <int, Offset>{
      for (final l in pose.landmarks.values)
        if (l.likelihood > .35) l.type.index: Offset(l.x, l.y),
    };
    final ls = pts[Joint.leftShoulder], rs = pts[Joint.rightShoulder];
    if (ls == null || rs == null) return null;
    final sideways = _rotation % 180 != 0;
    final size = Size((sideways ? height : width).toDouble(), (sideways ? width : height).toDouble());
    List<double>? signature;
    if (Platform.isAndroid) {
      final lh = pts[Joint.leftHip], rh = pts[Joint.rightHip];
      final top = (ls + rs) / 2, bottom = lh != null && rh != null ? (lh + rh) / 2 : top + Offset(0, (ls - rs).distance * 1.3);
      final w = math.max((ls - rs).distance * .7, (bottom - top).distance * .32);
      final torso = Rect.fromLTRB(math.min(top.dx, bottom.dx) - w / 2, top.dy + (bottom.dy - top.dy) * .12, math.max(top.dx, bottom.dx) + w / 2, top.dy + (bottom.dy - top.dy) * .9);
      signature = ClothesSignature.fromNv21(bytes, width, height, stride, torso, _rotation);
    }
    return BodyFrame(pts, size, signature, closer: closer);
  }

  /// Couleur moyenne du décor réel sous un point de l'écran (centre = 0, unité = hauteur).
  int? colorAt(Offset screen, double aspect, double digitalZoom) {
    final f = _last;
    if (f == null || state.value != CameraState.live) return null;
    final sideways = f.rotation % 180 != 0;
    final w = (sideways ? f.height : f.width).toDouble(), h = (sideways ? f.width : f.height).toDouble();
    final k = math.max(aspect / w, 1 / h) * digitalZoom / f.closer;
    return averageColor(f, Offset(screen.dx / k + w / 2, screen.dy / k + h / 2));
  }

  /// Moyenne sur un petit carré (3 % de la largeur) autour d'un point de l'image redressée.
  static int? averageColor(LumaFrame f, Offset at) {
    final b = f.bytes;
    if (b.length < f.stride * f.height * 3 ~/ 2) return null;
    double y = 0, u = 0, v = 0;
    var n = 0;
    final step = math.max(f.width, f.height) / 160;
    for (var j = -2.5; j <= 2.5; j++) {
      for (var i = -2.5; i <= 2.5; i++) {
        final p = ClothesSignature.toSensor(at + Offset(i * step, j * step), f.width, f.height, f.rotation);
        final x = p.dx.round(), r = p.dy.round();
        if (x < 0 || r < 0 || x >= f.width || r >= f.height) continue;
        final uv = f.stride * f.height + (r >> 1) * f.stride + (x & ~1);
        y += b[r * f.stride + x];
        v += b[uv] - 128;
        u += b[uv + 1] - 128;
        n++;
      }
    }
    if (n == 0) return null;
    y /= n;
    u /= n;
    v /= n;
    int c(double d) => d.round().clamp(0, 255);
    return 0xFF000000 | c(y + 1.402 * v) << 16 | c(y - .344 * u - .714 * v) << 8 | c(y + 1.772 * u);
  }

  void _measureLight(Uint8List b, int w, int h, int stride) {
    if (b.length < stride * h * 3 ~/ 2) return;
    var y = 0, u = 0, v = 0, n = 0;
    for (var j = h ~/ 16; j < h; j += h ~/ 8) {
      for (var i = w ~/ 24; i < w; i += w ~/ 12) {
        y += b[j * stride + i];
        final uv = stride * h + (j >> 1) * stride + (i & ~1);
        v += b[uv];
        u += b[uv + 1];
        n++;
      }
    }
    if (n == 0) return;
    light += (y / n / 255 - light) * .08;
    final dv = (v / n - 128) / 128, du = (u / n - 128) / 128;
    tintR += ((1 + dv * .8).clamp(.8, 1.15) - tintR) * .08;
    tintB += ((1 + du * .8).clamp(.8, 1.15) - tintB) * .08;
  }

  Future<void> dispose() async {
    _closed = true;
    onBody = null;
    onCapture = null;
    onFrame = null;
    _last = null;
    await _safe(() async => _frames?.cancel());
    final c = controller;
    controller = null;
    if (c != null) {
      await _safe(() async {
        if (c.value.isStreamingImages) await c.stopImageStream();
      });
      await _safe(c.dispose);
    }
    await _safe(() async => _detector?.close());
  }
}
