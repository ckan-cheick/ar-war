import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:ar_war/features/game/engine/math3d.dart';

enum HitZone {
  head(2.0),
  torso(1.0),
  limb(.75);

  const HitZone(this.multiplier);
  final double multiplier;
}

/// Index des points du corps (ordre ML Kit / BlazePose).
abstract final class Joint {
  static const nose = 0, leftEar = 7, rightEar = 8, leftShoulder = 11, rightShoulder = 12, leftElbow = 13, rightElbow = 14;
  static const leftWrist = 15, rightWrist = 16, leftHip = 23, rightHip = 24, leftKnee = 25, rightKnee = 26, leftAnkle = 27, rightAnkle = 28;
}

class BodyHit {
  const BodyHit(this.zone, this.distance);
  final HitZone zone;
  final double distance; // mètres, estimés d'après la taille du buste
}

/// Une vraie personne détectée par la caméra.
///
/// Les points sont gardés comme des DIRECTIONS du monde, prises avec l'orientation du téléphone au moment de l'image :
/// si le joueur tourne pendant l'analyse (30 à 80 ms), la cible reste au bon endroit.
class BodyTarget {
  BodyTarget({required this.rays, required this.time, this.signature});

  final Map<int, V3> rays;
  final double time;

  /// Couleurs des vêtements, pour savoir QUI est touché à plus de deux joueurs.
  final List<double>? signature;

  factory BodyTarget.fromScreen(Map<int, Offset> points, CameraRig rig, double time, {List<double>? signature}) =>
      BodyTarget(rays: {for (final e in points.entries) e.key: rig.ray(e.value)}, time: time, signature: signature);

  /// Même corps, tourné autour du joueur : là où il est un peu avant ou après l'image analysée.
  BodyTarget shifted(double yaw, double pitch) => BodyTarget(
      rays: {for (final e in rays.entries) e.key: direction(math.atan2(e.value.x, e.value.y) + yaw, math.asin(e.value.normalized.z.clamp(-1.0, 1.0)) + pitch)},
      time: time,
      signature: signature);

  /// Direction du haut du buste, ou null sans épaules.
  V3? get heading {
    final a = rays[Joint.leftShoulder], b = rays[Joint.rightShoulder];
    return a == null || b == null ? null : (a + b).normalized;
  }

  /// Distance estimée (mètres) d'après la taille apparente du buste.
  double get distance {
    final a = rays[Joint.leftShoulder], b = rays[Joint.rightShoulder], c = rays[Joint.leftHip], d = rays[Joint.rightHip];
    if (a == null || b == null) return 4;
    final torso = c == null || d == null ? 0.0 : (a + b).angleTo(c + d);
    return (.5 / math.max(math.max(torso, a.angleTo(b) * 1.2), .006)).clamp(.5, 80.0);
  }

  Offset? _p(CameraRig rig, int i) {
    final r = rays[i];
    return r == null ? null : rig.project(r * 4)?.pos;
  }

  static Offset _mid(Offset a, Offset b) => (a + b) / 2;

  /// Boîte autour du corps, pour le cadre de verrouillage.
  Rect? bounds(CameraRig rig) {
    Rect? box;
    for (final i in rays.keys) {
      final p = _p(rig, i);
      if (p == null) continue;
      final r = Rect.fromCircle(center: p, radius: .02);
      box = box == null ? r : box.expandToInclude(r);
    }
    return box;
  }

  /// Centre du buste à l'écran.
  Offset? chest(CameraRig rig) {
    final a = _p(rig, Joint.leftShoulder), b = _p(rig, Joint.rightShoulder);
    return a == null || b == null ? null : _mid(a, b) + Offset(0, (a - b).distance * .5);
  }

  /// Teste le point visé. [tolerance] : aide à la visée, en hauteurs d'écran.
  BodyHit? hitTest(CameraRig rig, Offset aim, {double tolerance = 0}) {
    final ls = _p(rig, Joint.leftShoulder), rs = _p(rig, Joint.rightShoulder);
    if (ls == null || rs == null) return null;
    final shoulders = _mid(ls, rs);
    final shoulderWidth = (ls - rs).distance;
    final lh = _p(rig, Joint.leftHip), rh = _p(rig, Joint.rightHip);
    // Hanches cachées (table, muret) : on prolonge le buste vers le bas.
    final hips = lh != null && rh != null ? _mid(lh, rh) : shoulders + Offset(0, math.max(shoulderWidth, .02) * 1.45);
    final torso = (hips - shoulders).distance;
    final scale = math.max(shoulderWidth, torso * .62);
    if (scale < .008) return null;
    final distance = (rig.focal * .5 / math.max(torso, shoulderWidth * 1.2)).clamp(.5, 80.0);

    final nose = _p(rig, Joint.nose);
    final head = nose != null ? nose + Offset(0, -scale * .06) : shoulders + (shoulders - hips) * .55;
    if ((aim - head).distance <= scale * .36 + tolerance * .5) return BodyHit(HitZone.head, distance);

    if (_toSegment(aim, shoulders, hips) <= math.max(shoulderWidth * .5, scale * .30) + scale * .10 + tolerance) {
      return BodyHit(HitZone.torso, distance);
    }
    const limbs = [
      (Joint.leftShoulder, Joint.leftElbow), (Joint.leftElbow, Joint.leftWrist), (Joint.rightShoulder, Joint.rightElbow), (Joint.rightElbow, Joint.rightWrist),
      (Joint.leftHip, Joint.leftKnee), (Joint.leftKnee, Joint.leftAnkle), (Joint.rightHip, Joint.rightKnee), (Joint.rightKnee, Joint.rightAnkle),
    ];
    for (final (a, b) in limbs) {
      final p = _p(rig, a), q = _p(rig, b);
      if (p != null && q != null && _toSegment(aim, p, q) <= scale * .17 + tolerance) return BodyHit(HitZone.limb, distance);
    }
    return null;
  }

  static double _toSegment(Offset p, Offset a, Offset b) {
    final ab = b - a, l2 = ab.distanceSquared;
    if (l2 < 1e-12) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / l2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }
}
