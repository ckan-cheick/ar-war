import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/surface_map.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/device_bridge.dart';
import 'package:ar_war/features/game/services/visual_tracking.dart';
import 'package:flutter_test/flutter_test.dart';

import 'film.dart';

double _deg(double rad) => rad * 180 / math.pi;
double _gap(CameraRig a, CameraRig b) => _deg(math.max(a.forward.angleTo(b.forward), a.up.angleTo(b.up)));

/// Boussole lente et tremblante, comme sur un téléphone sans gyroscope.
CameraRig _compass(CameraRig truth, CameraRig? last, math.Random r) {
  final t = truth.turned((r.nextDouble() - .5) * .10, (r.nextDouble() - .5) * .02);
  return last == null ? t : CameraRig.blend(last, t, .15);
}

void main() {
  test('la rotation est suivie au dixième de degré près, là où la boussole traîne', () {
    final film = Film(1), gyro = VisualGyro(), fusion = OrientationFusion(), r = math.Random(4);
    CameraRig? sensor;
    double worst = 0, worstSensor = 0;
    late CameraRig start, first;
    for (var i = 0; i < 90; i++) {
      final t = i / 30;
      final truth = CameraRig.level.turned(.55 * math.sin(t * 1.7), .20 * math.sin(t * 2.3));
      sensor = _compass(truth, sensor, r);
      fusion.sensor(sensor);
      fusion.visual(gyro.push(film.shoot(truth, gain: 1 + .15 * math.sin(t * 3)), Film.w, Film.h, Film.w));
      fusion.tick(1 / 30);
      if (i == 0) {
        start = fusion.rig;
        first = truth;
      }
      if (i > 0) {
        // Le nord de départ importe peu : on compare les mouvements.
        final mine = fusion.rig.yaw - start.yaw, real = truth.yaw - first.yaw;
        worst = math.max(worst, _deg((mine - real).abs()));
        worstSensor = math.max(worstSensor, _deg((sensor.yaw - truth.yaw).abs()));
      }
    }
    // ignore: avoid_print
    print('écart max image ${worst.toStringAsFixed(2)}°, capteur seul ${worstSensor.toStringAsFixed(2)}°, réussies ${gyro.good}/${gyro.frames}');
    expect(gyro.good, greaterThan(85));
    expect(worst, lessThan(1.2));
    expect(worstSensor, greaterThan(worst * 4));
  });

  test('téléphone immobile : aucun glissement en 5 secondes, même si une personne traverse', () {
    final film = Film(2), gyro = VisualGyro(), fusion = OrientationFusion();
    late CameraRig start;
    for (var i = 0; i < 150; i++) {
      fusion.sensor(CameraRig.level);
      fusion.visual(gyro.push(film.shoot(CameraRig.level, person: Rectangle(i * 4, 90, 130, 270)), Film.w, Film.h, Film.w));
      fusion.tick(1 / 30);
      if (i == 2) start = fusion.rig;
    }
    expect(_gap(start, fusion.rig), lessThan(.25));
  });

  test('image retournée par le capteur : même sens de rotation', () {
    for (final rotation in [0, 180]) {
      final film = Film(3), gyro = VisualGyro(), fusion = OrientationFusion()..sensor(CameraRig.level);
      for (var i = 0; i <= 10; i++) {
        fusion.visual(gyro.push(film.shoot(CameraRig.level.turned(i * .02, i * .01), rotation: rotation), Film.w, Film.h, Film.w, rotation: rotation));
      }
      expect(fusion.rig.yaw, closeTo(.2, .01), reason: 'rotation $rotation');
      expect(fusion.rig.pitch, closeTo(.1, .01), reason: 'rotation $rotation');
    }
  });

  test('image noire ou uniforme : les capteurs prennent le relais', () {
    final gyro = VisualGyro(), fusion = OrientationFusion();
    final black = Uint8List(Film.w * Film.h);
    for (var i = 0; i < 30; i++) {
      fusion.sensor(CameraRig.level.turned(i * .02, 0));
      final step = gyro.push(black, Film.w, Film.h, Film.w);
      expect(step, isNull);
      fusion.visual(step);
      fusion.tick(1 / 30);
    }
    expect(fusion.tracking, isFalse);
    expect(fusion.rig.yaw, closeTo(.58, .02));
  });

  test('mur uni : l\'impact s\'accroche à un détail voisin', () {
    // Mur presque blanc ; seul repère, un cadre de porte à 60 cm de l'impact.
    LumaLevel wall(double shift) {
      final im = LumaLevel(160, 88);
      for (var y = 0; y < 88; y++) {
        for (var x = 0; x < 160; x++) {
          final u = x - shift;
          im.px[y * 160 + x] = u > 104 && u < 112 && y > 26 || u > 104 && y > 20 && y <= 26 ? 70 : 190;
        }
      }
      return im;
    }

    List<LumaLevel> levels(double shift) {
      final a = wall(shift), b = LumaLevel(80, 44), c = LumaLevel(40, 22);
      a.halveInto(b);
      b.halveInto(c);
      return [a, b, c];
    }

    final map = SurfaceMap();
    map.push(0, levels(0), null, add: [(id: 1, frame: 0, at: const V3(0, 0, 4), up: const V3(0, -1, 0), floor: false)]);
    expect(map.owned, [1]);
    var out = <TrackedMark>[];
    for (var i = 1; i <= 12; i++) {
      out = map.push(i, levels(i * 1.0), null);
    }
    // 12 pixels de décalage sur l'image = 12 / (0,77 × 160).
    expect(out.single.at.x / out.single.at.z, closeTo(12 / (.77 * 160), .012));
  });

  test('mesure sur un autre cœur : rotation reçue et impact accroché', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final film = Film(7), g = GameEngine(mode: GameMode.training, primary: WeaponId.pistol, seed: 1);
    final rigs = <int, CameraRig>{};
    final t = VisualTracking(g, onRig: (id, rig) => rigs[id] = rig)
      ..replacesGyro = true
      ..fusion.sensor(CameraRig.level);
    final hole = Effect(EffectKind.hole, const V3(0, 4.2, 0), life: 45);
    g.effects.add(hole);
    Future<void> send(double yaw) async {
      final small = LumaLevel(160, 88);
      VisualGyro.reduce(film.shoot(CameraRig.level.turned(yaw, 0)), Film.w, Film.h, Film.w, 0, Film.w, Film.h, small);
      t.onFrame(CameraFrame(small.px, 160, 88, 0), 1);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }

    for (var i = 0; i < 40 && rigs.isEmpty; i++) {
      await send(0);
    }
    for (var i = 1; i <= 10; i++) {
      await send(i * .015);
    }
    expect(rigs[t.lastId]!.yaw, closeTo(.15, .01));
    expect(hole.anchored, isTrue);
    expect(hole.pos.x / hole.pos.y, closeTo(0, .01));
    t.dispose();
  });

  test('main qui tremble : l\'impact reste collé au mur affiché, à 60 images par seconde', () {
    // Écart en pixels du Galaxy A16 entre l'impact dessiné et le mur visible au même instant.
    (double, double) run({required int every, required double late, required bool predict, required bool still}) {
      final film = Film(12), gyro = VisualGyro(), fusion = OrientationFusion(), r = math.Random(3);
      CameraRig pose(double t) => still
          ? CameraRig.level
          : CameraRig.level.turned(.002 * math.sin(t * 38) + .0012 * math.sin(t * 50 + 1) + .12 * math.sin(t * 2), .0018 * math.sin(t * 40) + .06 * math.sin(t * 1.4));
      const px = .77 * 2080, holes = [V3(0, 4.2, 0), V3(.6, 4.2, .2), V3(-.5, 4.2, -.2)];
      Offset at(CameraRig c, V3 p) => Offset(p.dot(c.right) / p.dot(c.forward), -p.dot(c.up) / p.dot(c.forward)) * px;
      final pos = [...holes], map = SurfaceMap(), last = List.filled(3, Offset.zero);
      CameraRig? sensor;
      var measured = -1, n = 0;
      double gap = 0, jump = 0;
      for (var v = 0; v < 150; v++) {
        final t = v / 60 + .004, shown = pose((t * 30).floor() / 30);
        // Mesure arrivée entre-temps ?
        final ready = ((t - late) * 30).floor();
        if (ready >= 0 && ready ~/ every > measured) {
          measured = ready ~/ every;
          final truth = pose(measured * every / 30);
          sensor = _compass(truth, sensor, r);
          final step = gyro.push(film.shoot(truth, noise: 4), Film.w, Film.h, Film.w);
          fusion
            ..sensor(measured == 0 ? truth : sensor)
            ..visual(step, at: predict ? measured * every / 30 : null);
          final m = fusion.measured;
          V3 cam(V3 p) => V3(p.dot(m.right), -p.dot(m.up), p.dot(m.forward));
          if (measured == 0) {
            for (var h = 0; h < 3; h++) {
              pos[h] = m.withFocal(1).ray(at(truth, holes[h]) / px) * 4.2;
            }
          }
          final marks = map.push(measured, gyro.pyramid!, step, add: [if (measured == 0) for (var h = 0; h < 3; h++) (id: h, frame: 0, at: cam(pos[h]), up: cam(V3.up), floor: false)]);
          final to = [for (final k in marks) (k.id, m.right * k.at.x - m.up * k.at.y + m.forward * k.at.z)];
          final k = SurfaceMap.trust(to.map((e) => (pos[e.$1], e.$2)));
          for (final (h, p) in to) {
            pos[h] = V3.lerp(pos[h], p, k);
          }
        }
        fusion.tick(1 / 60, now: t);
        if (measured >= 0) {
          for (var h = 0; h < 3; h++) {
            final off = at(fusion.rig, pos[h]) - at(shown, holes[h]);
            if (v > 20) {
              gap += off.distanceSquared;
              jump += (off - last[h]).distanceSquared;
              n++;
            }
            last[h] = off;
          }
        }
      }
      return (math.sqrt(gap / n), math.sqrt(jump / n));
    }

    for (final c in [1.0, .2]) {
      contrast = c;
      for (final still in [true, false]) {
        final before = run(every: 2, late: .045, predict: false, still: still), now = run(every: 1, late: .015, predict: true, still: still);
        final plain = run(every: 1, late: .015, predict: false, still: still);
        String f((double, double) x) => 'écart ${x.$1.toStringAsFixed(1)} / tremblement ${x.$2.toStringAsFixed(1)} px';
        // ignore: avoid_print
        print('contraste $c ${still ? 'immobile' : 'en mouvement'} : avant ${f(before)}, sans anticipation ${f(plain)}, maintenant ${f(now)}');
        expect(now.$2, lessThan(still ? 1 : before.$2 * .6));
        expect(now.$1, lessThan(still ? 2 : before.$1 / 3));
      }
    }
    contrast = 1;
  });

  test('une image se traite assez vite', () {
    final film = Film(6), gyro = VisualGyro(), images = [for (var i = 0; i < 8; i++) film.shoot(CameraRig.level.turned(i * .02, 0))];
    final w = Stopwatch()..start();
    for (var n = 0; n < 40; n++) {
      for (final im in images) {
        gyro.push(im, Film.w, Film.h, Film.w);
      }
    }
    // ignore: avoid_print
    print('${(w.elapsedMicroseconds / 320 / 1000).toStringAsFixed(2)} ms par image sur le PC');
  });
}
