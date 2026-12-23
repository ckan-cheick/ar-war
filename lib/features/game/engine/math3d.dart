import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Vecteur 3D minimal. Repère du monde : X = est, Y = nord, Z = haut (celui des capteurs Android), en mètres.
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;

  static const zero = V3(0, 0, 0);
  static const up = V3(0, 0, 1);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  V3 operator -() => V3(-x, -y, -z);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));

  V3 get normalized {
    final l = length;
    return l < 1e-9 ? this : this * (1 / l);
  }

  /// Angle (radians) entre deux directions.
  double angleTo(V3 o) => math.acos((normalized.dot(o.normalized)).clamp(-1.0, 1.0));

  /// Rotation autour d'un axe unitaire (formule de Rodrigues).
  V3 rotated(V3 axis, double angle) {
    final c = math.cos(angle), s = math.sin(angle);
    return this * c + axis.cross(this) * s + axis * (axis.dot(this) * (1 - c));
  }

  static V3 lerp(V3 a, V3 b, double t) => a + (b - a) * t;

  @override
  String toString() => 'V3(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, ${z.toStringAsFixed(3)})';
}

/// Rotation de l'affichage par rapport à la position naturelle du téléphone.
enum DisplayTurn { portrait, landscapeLeft, landscapeRight }

/// Point projeté à l'écran. Origine au centre, unité = hauteur de l'écran, Y vers le bas.
class Projected {
  const Projected(this.pos, this.depth);
  final Offset pos;
  final double depth;
}

/// Caméra du joueur : trois axes dans le monde et une focale (en hauteurs d'écran).
class CameraRig {
  const CameraRig({required this.right, required this.up, required this.forward, this.focal = 1.6});

  final V3 right, up, forward;
  final double focal;

  /// Regard horizontal vers le nord : position de départ sans capteur.
  static const level = CameraRig(right: V3(1, 0, 0), up: V3(0, 0, 1), forward: V3(0, 1, 0));

  /// Depuis le quaternion Android (téléphone → monde).
  factory CameraRig.fromQuaternion(double qx, double qy, double qz, double qw, DisplayTurn turn, {double focal = 1.6}) {
    final ex = V3(1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy + qz * qw), 2 * (qx * qz - qy * qw));
    final ey = V3(2 * (qx * qy - qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz + qx * qw));
    final ez = V3(2 * (qx * qz + qy * qw), 2 * (qy * qz - qx * qw), 1 - 2 * (qx * qx + qy * qy));
    // La caméra arrière regarde vers -Z du téléphone.
    return switch (turn) {
      DisplayTurn.landscapeLeft => CameraRig(right: -ey, up: ex, forward: -ez, focal: focal),
      DisplayTurn.landscapeRight => CameraRig(right: ey, up: -ex, forward: -ez, focal: focal),
      DisplayTurn.portrait => CameraRig(right: ex, up: ey, forward: -ez, focal: focal),
    };
  }

  double get yaw => math.atan2(forward.x, forward.y);
  double get pitch => math.asin(forward.normalized.z.clamp(-1.0, 1.0));

  CameraRig withFocal(double f) => CameraRig(right: right, up: up, forward: forward, focal: f);

  /// Décalage au doigt (ou à la souris) ajouté aux capteurs.
  CameraRig turned(double yaw, double pitch) {
    final r1 = right.rotated(V3.up, -yaw), u1 = up.rotated(V3.up, -yaw), f1 = forward.rotated(V3.up, -yaw);
    return CameraRig(right: r1, up: u1.rotated(r1, pitch), forward: f1.rotated(r1, pitch), focal: focal);
  }

  /// Lissage entre deux orientations, avec ré-orthogonalisation.
  static CameraRig blend(CameraRig a, CameraRig b, double t) {
    final f = V3.lerp(a.forward, b.forward, t).normalized;
    final u0 = V3.lerp(a.up, b.up, t);
    final r = f.cross(u0).normalized;
    if (r.length < .5) return b;
    return CameraRig(right: r, up: r.cross(f), forward: f, focal: b.focal);
  }

  /// Null si le point est derrière le joueur.
  Projected? project(V3 p) {
    final d = p.dot(forward);
    if (d < .05) return null;
    return Projected(Offset(p.dot(right) / d * focal, -p.dot(up) / d * focal), d);
  }

  /// Direction du monde visée par un point de l'écran.
  V3 ray(Offset s) => (forward * focal + right * s.dx + up * -s.dy).normalized;
}

/// Direction horizontale d'azimut [yaw], inclinée de [pitch].
V3 direction(double yaw, double pitch) =>
    V3(math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch));
