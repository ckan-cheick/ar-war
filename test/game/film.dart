import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';

/// 1 = mur très texturé, 0,2 = peinture presque unie.
double contrast = 1;

/// Fausse caméra : filme un mur texturé (plan y = 3 m) et un sol, avec bruit de capteur et exposition variable.
class Film {
  Film(int seed) : _r = math.Random(seed) {
    final r = math.Random(seed);
    for (var o = 0; o < 4; o++) {
      _grids.add(Float32List.fromList(List.generate(64 * 64, (_) => r.nextDouble() * 2 - 1)));
    }
  }
  static const w = 640, h = 360;

  final math.Random _r;
  final _grids = <Float32List>[];

  double _texture(double x, double y) {
    var s = 0.0, a = 60.0 * contrast, f = 1.6;
    for (final g in _grids) {
      final u = x * f + 640, v = y * f + 640, i = u.floor(), j = v.floor(), p = u - i, q = v - j;
      double at(int a, int b) => g[(b & 63) * 64 + (a & 63)];
      s += a * ((at(i, j) * (1 - p) + at(i + 1, j) * p) * (1 - q) + (at(i, j + 1) * (1 - p) + at(i + 1, j + 1) * p) * q);
      a *= .6;
      f *= 2.1;
    }
    return s;
  }

  Uint8List shoot(CameraRig c, {V3 eye = V3.zero, double gain = 1, double noise = 3, int rotation = 0, Rectangle? person}) {
    const f = VisualGyro.focalPerWidth * w;
    final out = Uint8List(w * h);
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        final d = c.forward + c.right * ((i - w / 2 + .5) / f) - c.up * ((j - h / 2 + .5) / f);
        var l = 120.0;
        final wall = d.y > .01 ? (3 - eye.y) / d.y : 1e9, floor = d.z < -.01 ? (-1.5 - eye.z) / d.z : 1e9;
        if (wall < floor && wall < 1e8) {
          l += _texture(eye.x + d.x * wall, eye.z + d.z * wall);
        } else if (floor < 1e8) {
          l += _texture(eye.x + d.x * floor + 20, eye.y + d.y * floor) * .7;
        }
        if (person != null && person.has(i, j)) l = 60 + ((i ~/ 12 + j ~/ 12).isEven ? 40 : 0);
        l = l * gain + (_r.nextDouble() + _r.nextDouble() - 1) * noise * 2;
        // Une image « retournée » par le capteur se lit à l'envers.
        out[rotation == 180 ? (h - 1 - j) * w + w - 1 - i : j * w + i] = l.clamp(0, 255).toInt();
      }
    }
    return out;
  }
}

class Rectangle {
  const Rectangle(this.x, this.y, this.w, this.h);
  final int x, y, w, h;
  bool has(int i, int j) => i >= x && j >= y && i < x + w && j < y + h;
}

