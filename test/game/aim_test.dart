import 'dart:math' as math;

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Personne debout à [d] mètres, dans la direction [yaw].
BodyTarget _person(double yaw, double d, double time) {
  V3 at(double side, double z) => (direction(yaw, 0) * d + V3(math.cos(yaw), -math.sin(yaw), 0) * side + V3(0, 0, z)).normalized;
  return BodyTarget(time: time, rays: {
    Joint.nose: at(0, .10), Joint.leftShoulder: at(-.18, -.12), Joint.rightShoulder: at(.18, -.12), Joint.leftHip: at(-.12, -.62), Joint.rightHip: at(.12, -.62), //
  });
}

CameraRig _aimAt(double yaw) {
  final f = direction(yaw, -.05), r = f.cross(V3.up).normalized;
  return CameraRig(right: r, up: r.cross(f), forward: f, focal: 1.67);
}

/// Le tireur suit parfaitement ce que l'écran lui montre. Rend la part de tirs qui touchent : (avant, maintenant).
(double, double) _duel(double Function(double t) path, {double distance = 4, double every = .14, double delay = .13}) {
  final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle, seed: 4, aimAssist: .016);
  final queue = <(double, BodyTarget)>[];
  var next = 0.0, old = 0, shots = 0, seen = 0;
  BodyTarget? last;
  final r = math.Random(2);
  for (var i = 0; i < 60 * 40; i++) {
    const dt = 1 / 60;
    if (g.time >= next) {
      next = g.time + every;
      queue.add((g.time + delay, _person(path(g.time) + (r.nextDouble() - .5) * .006, distance, g.time)));
    }
    while (queue.isNotEmpty && queue.first.$1 <= g.time) {
      g.body = last = queue.removeAt(0).$2;
    }
    g.weapons.first
      ..mag = 30
      ..spare = 3;
    g.updateCamera(_aimAt(path(g.time - GameEngine.displayDelay)), dt);
    g
      ..setTrigger(i > 60)
      ..tick(dt);
    g.drain();
    if (g.shots > seen) {
      seen = g.shots;
      shots++;
      final a = r.nextDouble() * math.pi * 2, d = math.sqrt(r.nextDouble()) * g.spread;
      if (last?.hitTest(g.rig, g.recoil + Offset(math.cos(a) * d, math.sin(a) * d), tolerance: .015) != null) old++;
    }
  }
  return (old / shots, g.hits / g.shots);
}

void main() {
  test('viser une personne qui bouge touche presque toujours', () {
    final cases = {
      'immobile': (_duel((t) => 0)),
      'marche à 3 m': _duel((t) => .45 * math.asin(math.sin(t * .9)), distance: 3),
      'esquives rapides à 4 m': _duel((t) => .22 * math.sin(t * 3)),
      'esquives, téléphone chaud': _duel((t) => .22 * math.sin(t * 3), every: .2, delay: .2),
      'loin (8 m), en marchant': _duel((t) => .15 * math.sin(t * 1.5), distance: 8),
    };
    for (final e in cases.entries) {
      // ignore: avoid_print
      print('${e.key} : avant ${(e.value.$1 * 100).round()} %, maintenant ${(e.value.$2 * 100).round()} %');
    }
    expect(cases['immobile']!.$2, greaterThan(.9));
    for (final v in cases.values.take(4)) {
      expect(v.$2, greaterThan(.8));
    }
    for (final v in cases.values) {
      expect(v.$2, greaterThanOrEqualTo(v.$1 - .03));
    }
  });

  test('un tir à côté reste raté, et une seule touche par balle', () {
    final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle, seed: 1, aimAssist: .016);
    g.updateCamera(_aimAt(.35), 0);
    for (var i = 0; i < 120; i++) {
      if (i % 8 == 0) g.body = _person(0, 4, math.max(0, g.time - .1));
      g
        ..setTrigger(true)
        ..tick(1 / 60);
    }
    expect(g.shots, greaterThan(5));
    expect(g.hits, 0);
  });

  test('personne vue seulement après le tir : la touche est rattrapée et le trou effacé', () {
    final g = GameEngine(mode: GameMode.duel, primary: WeaponId.sniper, seed: 1)..aim = 1;
    g.updateCamera(_aimAt(0), 0);
    g.aiming = true;
    for (var i = 0; i < 40; i++) {
      g.tick(1 / 60);
    }
    g
      ..setTrigger(true)
      ..tick(1 / 60)
      ..setTrigger(false);
    expect((g.shots, g.hits), (1, 0));
    final at = g.time;
    g.tick(1 / 60);
    g.body = _person(0, 4, at);
    expect((g.hits, g.lateHits), (1, 1));
    expect(g.effects.where((e) => e.kind == EffectKind.hole), isEmpty);
    expect(g.drain().where((e) => e.type == GameEventType.outgoingHit), hasLength(1));
  });

  test('grenade : éclate sur la personne visée et la blesse, même perdue de vue', () {
    for (final d in [2.0, 3.0, 4.5, 6.0]) {
      final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle, seed: 1);
      g.updateCamera(_aimAt(0), 0);
      g.body = _person(.06, d, 0);
      g.throwGrenade();
      var t = 0.0;
      while (g.thrown.isNotEmpty && t < 3) {
        g.tick(1 / 60);
        t += 1 / 60;
        if (t > .1) g.updateCamera(_aimAt(1.2), 0); // le joueur se met à l'abri
      }
      final hit = g.drain().where((e) => e.type == GameEventType.outgoingHit).toList();
      expect(hit, hasLength(1), reason: 'à $d m');
      expect(hit.single.amount, greaterThan(300), reason: 'à $d m');
      expect(t, lessThan(1.2));
    }
  });

  test('grenade : ne blesse pas quelqu\'un qui est loin du point de chute', () {
    final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle, seed: 1);
    g.updateCamera(_aimAt(1.3), 0);
    g.body = _person(-.6, 6, 0);
    g.throwGrenade();
    for (var i = 0; i < 180; i++) {
      g.tick(1 / 60);
    }
    expect(g.thrown, isEmpty);
    expect(g.drain().where((e) => e.type == GameEventType.outgoingHit), isEmpty);
  });

  test('vue rapprochée : même place à l\'écran, et choisie pour une personne éloignée', () {
    BodyFrame frame(double torso, {int closer = 1, Offset at = Offset.zero}) {
      final c = const Offset(320, 180) + at, h = torso * 360;
      return BodyFrame({Joint.leftShoulder: c + Offset(-h * .3, -h / 2), Joint.rightShoulder: c + Offset(h * .3, -h / 2), Joint.leftHip: c + Offset(-h * .2, h / 2), Joint.rightHip: c + Offset(h * .2, h / 2)}, const Size(640, 360), null, closer: closer);
    }

    final wide = frame(.1).toScreen(2, 1), near = frame(.2, closer: 2).toScreen(2, 1);
    for (final k in wide.keys) {
      expect((wide[k]! - near[k]!).distance, lessThan(1e-9));
    }
    expect(BodyCamera.nextCloser(null, 1), isTrue);
    expect(BodyCamera.nextCloser(null, 2), isFalse);
    expect(BodyCamera.nextCloser(frame(.10), 1), isTrue);
    expect(BodyCamera.nextCloser(frame(.10, at: const Offset(200, 0)), 1), isFalse, reason: 'hors du centre');
    expect(BodyCamera.nextCloser(frame(.30), 1), isFalse);
    expect(BodyCamera.nextCloser(frame(.25, closer: 2), 2), isTrue);
    expect(BodyCamera.nextCloser(frame(.60, closer: 2), 2), isFalse);
  });
}
