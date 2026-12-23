import 'dart:math' as math;

import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/surface_map.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';
import 'package:flutter_test/flutter_test.dart';

import 'film.dart';

typedef _Result = ({double worst, double mean, double shape, double angle, int locked, int frames, double ms});

V3 _cam(CameraRig c, V3 p) => V3(p.dot(c.right), -p.dot(c.up), p.dot(c.forward));

/// Tire [holes] sur le mur (plan y = 3 m) puis se déplace. Les écarts sont en pixels du Galaxy A16.
_Result _play({required CameraRig Function(double t) look, required V3 Function(double t) walk, double seconds = 3, double texture = 1, double noise = 4, Rectangle? Function(int i)? person, bool Function(double t)? judge}) {
  contrast = texture;
  final film = Film(21), gyro = VisualGyro(), map = SurfaceMap(), clock = Stopwatch();
  const px = .77 * 2080, holes = [Offset3(0, 0), Offset3(.35, .12), Offset3(-.3, .2), Offset3(.15, -.25), Offset3(-.2, -.12)];
  final centre = look(0).forward * (3 / look(0).forward.y);
  V3 hole(int k) => V3(centre.x + holes[k].x, 3, centre.z + holes[k].z);
  final last = <int, V3>{};
  double worst = 0, sum = 0, shape = 0;
  var n = 0, locked = 0, judged = 0;
  final frames = (seconds * 30).round();
  for (var i = 0; i < frames; i++) {
    final t = i / 30, c = look(t), eye = walk(t);
    final image = film.shoot(c, eye: eye, noise: noise, gain: 1 + .1 * math.sin(t * 2), person: person?.call(i));
    clock.start();
    final step = gyro.push(image, Film.w, Film.h, Film.w);
    final add = <NewMark>[
      // Un tir toutes les 3 images ; le jeu ne connaît pas la vraie distance et suppose 4,2 m.
      if (i % 3 == 1 && i ~/ 3 < holes.length) (id: i ~/ 3, frame: i, at: _cam(c, hole(i ~/ 3) - eye).normalized * 4.2, up: _cam(c, V3.up), floor: false),
    ];
    final out = map.push(i, gyro.pyramid!, step, add: add);
    clock.stop();
    if (i < 18 || judge != null && !judge(t)) continue;
    judged++;
    if (out.length == holes.length) locked++;
    for (final m in out) {
      last[m.id] = m.at;
    }
    final off = <V3>[];
    for (final m in out) {
      final p = _cam(c, hole(m.id) - eye);
      off.add(V3((m.at.x / m.at.z - p.x / p.z) * px, (m.at.y / m.at.z - p.y / p.z) * px, 0));
    }
    for (final o in off) {
      worst = math.max(worst, o.length);
      sum += o.length;
      n++;
      for (final q in off) {
        shape = math.max(shape, (o - q).length);
      }
    }
  }
  contrast = 1;
  final r = (worst: worst, mean: n == 0 ? 999.0 : sum / n, shape: shape, angle: map.surfaces.isEmpty ? 0.0 : map.surfaces.last.angle * 180 / math.pi, locked: locked, frames: judged, ms: clock.elapsedMicroseconds / 1000 / frames);
  // ignore: avoid_print
  print('écart moyen ${r.mean.toStringAsFixed(1)} px, max ${r.worst.toStringAsFixed(1)}, entre trous ${r.shape.toStringAsFixed(1)}, angle ${r.angle.toStringAsFixed(0)}°, suivi ${r.locked}/${r.frames}, murs ${map.surfaces.length}, ${r.ms.toStringAsFixed(1)} ms');
  return r;
}

class Offset3 {
  const Offset3(this.x, this.z);
  final double x, z;
}

void main() {
  test('mur de face, en marchant et en tournant', () {
    final r = _play(look: (t) => CameraRig.level.turned(-.12 * math.sin(t * 1.4), .05 * math.sin(t * 2)), walk: (t) => V3(.6 * math.sin(t), .2 * t, .03 * math.sin(t * 9)));
    expect(r.locked, r.frames);
    expect(r.mean, lessThan(3));
  });

  test('mur vu de biais (35°) : les trous restent en place et l\'inclinaison est découverte', () {
    final r = _play(look: (t) => CameraRig.level.turned(.61 - .10 * math.sin(t * 1.4), 0), walk: (t) => V3(.7 * math.sin(t * 1.2), 0, 0), seconds: 4);
    expect(r.locked, greaterThan(r.frames * .95));
    expect(r.mean, lessThan(5));
    expect(r.angle.abs(), closeTo(35, 10));
  });

  test('peinture presque unie', () {
    final r = _play(texture: .2, look: (t) => CameraRig.level.turned(-.1 * math.sin(t * 1.4), 0), walk: (t) => V3(.4 * math.sin(t), 0, 0));
    expect(r.locked, greaterThan(r.frames * .9));
    expect(r.mean, lessThan(5));
  });

  test('une personne traverse devant le mur', () {
    final r = _play(look: (t) => CameraRig.level.turned(.03 * math.sin(t * 2), 0), walk: (t) => V3(.2 * math.sin(t), 0, 0), person: (i) => Rectangle(i * 9 - 150, 60, 130, 300));
    expect(r.locked, greaterThan(r.frames * .8));
    expect(r.mean, lessThan(4));
  });

  test('regarder ailleurs puis revenir : les trous sont retrouvés', () {
    final r = _play(seconds: 4, look: (t) => CameraRig.level.turned(t < 1 ? 0 : t < 3 ? 1.1 * math.sin((t - 1) * math.pi / 2) : 0, 0), walk: (t) => V3(.15 * t, 0, 0), judge: (t) => t > 3.3);
    expect(r.locked, greaterThan(r.frames * .9));
    expect(r.mean, lessThan(5));
  });

  test('s\'approcher du mur : les trous grossissent avec lui', () {
    final r = _play(look: (t) => CameraRig.level.turned(.04 * math.sin(t * 3), 0), walk: (t) => V3(.2 * math.sin(t), .5 * t, 0));
    expect(r.locked, greaterThan(r.frames * .9));
    expect(r.mean, lessThan(5));
  });
}
