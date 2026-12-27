import 'dart:math' as math;

import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/visual_gyro.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'harness.dart';

GameEngine _game([int seed = 1, GameMode mode = GameMode.training]) => GameEngine(mode: mode, primary: WeaponId.rifle, seed: seed);

void _look(GameEngine g, V3 at) {
  final f = at.normalized, right = f.cross(V3.up).normalized;
  g.updateCamera(CameraRig(right: right, up: right.cross(f), forward: f, focal: 1.67), 0);
}

void main() {
  setUpAll(bootServices);

  test('les objets apparaissent devant le joueur, visibles, séparés, et jamais pris tout seuls', () {
    for (var seed = 0; seed < 40; seed++) {
      final g = _game(seed), r = math.Random(seed);
      _look(g, direction(r.nextDouble() * 6, r.nextDouble() * .6 - .3));
      for (final k in PickupKind.values.take(4)) {
        g.dropPickup(k);
      }
      expect(g.pickups, hasLength(4));
      final at = [for (final p in g.pickups) g.rig.project(p.pos)!.pos];
      for (final o in at.take(3)) {
        expect(o.dx.abs(), lessThan(1.0), reason: 'dans l\'écran');
        expect(o.dy.abs(), lessThan(.45));
      }
      expect(at.every((o) => o.distance > .25), isTrue, reason: 'à côté du viseur');
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < i; j++) {
          expect((at[i] - at[j]).distance, greaterThan(.2));
        }
      }
    }
  });

  test('un tremblement de la mesure ne se voit presque plus, un vrai geste est suivi', () {
    final g = _game()..dropPickup(PickupKind.ammo);
    final r = math.Random(3), kind = g.pickups.single;
    double jitter = 0, raw = 0;
    Offset? last, lastRaw;
    for (var i = 0; i < 240; i++) {
      _look(g, direction((r.nextDouble() - .5) * .003, (r.nextDouble() - .5) * .003));
      g.tick(1 / 60);
      final now = g.rig.project(kind.pos)!.pos;
      if (i > 60) {
        jitter += (kind.shown! - last!).distance;
        raw += (now - lastRaw!).distance;
      }
      last = kind.shown;
      lastRaw = now;
    }
    // ignore: avoid_print
    print('tremblement gardé : ${(jitter / raw * 100).round()} %');
    expect(jitter, lessThan(raw * .3));
    var worst = 0.0;
    for (var i = 0; i < 60; i++) {
      _look(g, direction(i / 60 * .8, 0));
      g.tick(1 / 60);
      worst = math.max(worst, (kind.shown! - g.rig.project(kind.pos)!.pos).distance);
    }
    expect(worst, lessThan(.03), reason: 'moins de 3 % de la hauteur, en plein mouvement');
  });

  test('effet de chaque objet', () {
    void take(GameEngine g, PickupKind k) {
      g.dropPickup(k);
      _look(g, g.pickups.single.pos);
      for (var i = 0; i < 50; i++) {
        g.tick(1 / 60);
      }
      expect(g.pickups, isEmpty);
    }

    final g = _game()..hp = 100..sinceHurt = 0; // sinon la santé remonte déjà toute seule
    take(g, PickupKind.medkit);
    expect(g.hp, 350);
    take(g, PickupKind.grenade);
    expect(g.grenades, 4);
    take(g, PickupKind.armor);
    g.hurt(100);
    expect(g.hp, closeTo(350 - 40, .01));
    expect(g.armor, 140);
    take(g, PickupKind.piercing);
    expect(g.piercing, 60);
    g.setTrigger(true);
    g.tick(1 / 60);
    expect(g.piercing, 59);
  });

  test('un objet oublié s\'en va, sauf les munitions', () {
    final g = _game()..dropPickup(PickupKind.armor)..dropPickup(PickupKind.ammo);
    for (var i = 0; i < 31 * 20; i++) {
      g.tick(.05);
    }
    expect(g.pickups.map((p) => p.kind), contains(PickupKind.ammo));
    expect(g.pickups.where((p) => p.age > 30 && p.kind != PickupKind.ammo), isEmpty);
  });

  test('une image floue isolée ne fait pas sauter le décor vers la boussole', () {
    final f = OrientationFusion()..sensor(CameraRig.level);
    var now = 0.0;
    for (var i = 0; i < 20; i++) {
      now += 1 / 30;
      f..tick(1 / 30, now: now)..visual(rotation(0, 0, 0), at: now);
    }
    // La boussole part de 3 degrés sur le côté pendant qu'une image est illisible.
    f..sensor(CameraRig.level.turned(.05, 0))..tick(1 / 30, now: now + 1 / 30)..visual(null, at: now + 1 / 30);
    expect(f.rig.forward.angleTo(CameraRig.level.forward), lessThan(.002));
    // Plusieurs de suite : elle reprend la main.
    for (var i = 2; i < 12; i++) {
      f..tick(1 / 30, now: now + i / 30)..visual(null, at: now + i / 30);
    }
    f.sensor(CameraRig.level.turned(.15, 0));
    expect(f.rig.forward.angleTo(CameraRig.level.forward), greaterThan(.05));
  });

  testWidgets('ravitaillement à l\'écran', (t) async {
    await openApp(t, AppRoutes.game, arguments: const MatchSetup(mode: GameMode.training, weapon: WeaponId.rifle), size: const Size(844, 390));
    final c = Get.find<GameController>();
    for (var i = 0; i < 80 && !c.ready.value; i++) {
      await settle(t, rounds: 1);
    }
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final g = c.engine..armor = 130..piercing = 42;
    for (final (i, k) in PickupKind.values.indexed) {
      g.pickups.add(Pickup(k, direction(g.rig.yaw + const [-.45, -.24, .24, .45, 1.2][i], g.rig.pitch + .06) * 2.4));
    }
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await shot(t, 'jeu_ravitaillement');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
