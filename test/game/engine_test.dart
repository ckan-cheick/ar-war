import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/clothes_signature.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:flutter_test/flutter_test.dart';

/// Une personne debout face au joueur, centrée sur [c], haute de [h] (hauteurs d'écran).
Map<int, Offset> person(Offset c, double h) => {
      Joint.nose: c + Offset(0, -.42 * h), Joint.leftEar: c + Offset(.03 * h, -.43 * h), Joint.rightEar: c + Offset(-.03 * h, -.43 * h),
      Joint.leftShoulder: c + Offset(.11 * h, -.30 * h), Joint.rightShoulder: c + Offset(-.11 * h, -.30 * h),
      Joint.leftElbow: c + Offset(.17 * h, -.14 * h), Joint.rightElbow: c + Offset(-.17 * h, -.14 * h),
      Joint.leftWrist: c + Offset(.19 * h, 0), Joint.rightWrist: c + Offset(-.19 * h, 0),
      Joint.leftHip: c + Offset(.06 * h, 0), Joint.rightHip: c + Offset(-.06 * h, 0),
      Joint.leftKnee: c + Offset(.06 * h, .24 * h), Joint.rightKnee: c + Offset(-.06 * h, .24 * h),
      Joint.leftAnkle: c + Offset(.06 * h, .47 * h), Joint.rightAnkle: c + Offset(-.06 * h, .47 * h),
    };

void run(GameEngine g, double seconds, {void Function()? each}) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    each?.call();
    g.tick(1 / 60);
  }
}

void main() {
  group('caméra', () {
    test('téléphone vertical en paysage, face au nord : regard horizontal, haut en haut', () {
      // Paysage gauche : X du téléphone vers le haut, -Y vers la droite (est), -Z vers le nord.
      // Colonnes de la rotation : ex = haut, ey = ouest, ez = sud.  =>  quaternion (x,y,z,w) = (.5,-.5,... ) vérifié par les axes obtenus.
      final rig = CameraRig.fromQuaternion(.5, -.5, .5, .5, DisplayTurn.landscapeLeft);
      expect(rig.right.cross(rig.up).dot(rig.forward), closeTo(-1, 1e-9), reason: 'repère direct');
      for (final a in [rig.right, rig.up, rig.forward]) {
        expect(a.length, closeTo(1, 1e-9));
      }
      final flipped = CameraRig.fromQuaternion(.5, -.5, .5, .5, DisplayTurn.landscapeRight);
      expect((flipped.right + rig.right).length, closeTo(0, 1e-9));
      expect((flipped.forward - rig.forward).length, closeTo(0, 1e-9));
    });

    test('téléphone tenu debout en paysage : quaternion calculé depuis les axes', () {
      // ex(téléphone)=haut(0,0,1), ey=ouest(-1,0,0), ez=sud(0,-1,0)
      const ex = V3(0, 0, 1), ey = V3(-1, 0, 0), ez = V3(0, -1, 0);
      final w = math.sqrt(math.max(0, 1 + ex.x + ey.y + ez.z)) / 2;
      final q = (
        (ey.z - ez.y) / (4 * w), (ez.x - ex.z) / (4 * w), (ex.y - ey.x) / (4 * w), w, //
      );
      final rig = CameraRig.fromQuaternion(q.$1, q.$2, q.$3, q.$4, DisplayTurn.landscapeLeft);
      expect(rig.forward.y, closeTo(1, 1e-6), reason: 'regarde le nord');
      expect(rig.up.z, closeTo(1, 1e-6), reason: 'le haut de l\'écran est en haut');
      expect(rig.right.x, closeTo(1, 1e-6), reason: 'l\'est est à droite');
    });

    test('projeter puis viser revient au même point', () {
      final rig = CameraRig.level.turned(.7, -.3).withFocal(1.5);
      for (final o in const [Offset.zero, Offset(.4, -.2), Offset(-.8, .45)]) {
        expect((rig.project(rig.ray(o) * 7)!.pos - o).distance, lessThan(1e-9));
      }
      expect(rig.project(rig.forward * -3), isNull);
      expect(CameraRig.level.turned(.5, 0).yaw, closeTo(.5, 1e-9));
      expect(CameraRig.level.turned(0, .4).pitch, closeTo(.4, 1e-9));
    });
  });

  group('tir sur une vraie personne', () {
    const rig = CameraRig.level;
    final body = BodyTarget.fromScreen(person(Offset.zero, .8), rig, 0);
    test('tête, buste, membres et à côté', () {
      expect(body.hitTest(rig, const Offset(0, -.34))!.zone, HitZone.head);
      expect(body.hitTest(rig, const Offset(0, -.12))!.zone, HitZone.torso);
      expect(body.hitTest(rig, const Offset(.05, .2))!.zone, HitZone.limb);
      expect(body.hitTest(rig, const Offset(.40, -.1)), isNull);
      expect(body.hitTest(rig, const Offset(0, -.49)), isNull);
    });
    test('la distance estimée est réaliste', () {
      expect(body.hitTest(rig, const Offset(0, -.12))!.distance, inInclusiveRange(2.0, 4.5));
      final far = BodyTarget.fromScreen(person(Offset.zero, .16), rig, 0);
      expect(far.hitTest(rig, const Offset(0, -.02))!.distance, inInclusiveRange(12, 20));
    });
    test('si le téléphone tourne pendant l\'analyse, la cible reste en place dans le monde', () {
      final turned = rig.turned(.15, 0);
      final chest = body.chest(turned)!;
      expect(chest.dx, lessThan(-.2));
      expect(body.hitTest(turned, chest)!.zone, HitZone.torso);
      expect(body.hitTest(turned, const Offset(0, -.12)), isNull);
    });
    test('jambes cachées derrière une table : le buste reste touchable', () {
      final half = person(Offset.zero, .8)..removeWhere((k, _) => k >= Joint.leftHip);
      final b = BodyTarget.fromScreen(half, rig, 0);
      expect(b.hitTest(rig, const Offset(0, -.12))!.zone, HitZone.torso);
    });
  });

  group('armes', () {
    GameEngine game(WeaponId w) => GameEngine(mode: GameMode.training, primary: w, seed: 1);

    test('fusil automatique : cadence, chargeur vide, rechargement automatique', () {
      final g = game(WeaponId.rifle)..setTrigger(true);
      run(g, 1);
      expect(g.shots, inInclusiveRange(9, 11));
      run(g, 2.2);
      expect(g.ammo.mag, 0);
      run(g, .3);
      expect(g.reload, isNotNull);
      run(g, 2.3);
      expect(g.reload, isNull);
      expect(g.ammo.spare, 2);
      expect(g.ammo.mag, greaterThan(20));
      final e = g.drain().map((e) => e.type).toSet();
      expect(e, containsAll([GameEventType.shot, GameEventType.magOut, GameEventType.magIn, GameEventType.slide]));
    });

    test('pistolet : une pression = une balle', () {
      final g = game(WeaponId.pistol)..setTrigger(true);
      run(g, 1);
      expect(g.shots, 1);
      g
        ..setTrigger(false)
        ..setTrigger(true);
      run(g, .2);
      expect(g.shots, 2);
    });

    test('sniper : lunette, culasse, une balle dans la tête suffit presque', () {
      final g = game(WeaponId.sniper)..toggleAim();
      run(g, .5);
      expect(g.scoped, isTrue);
      g.body = BodyTarget.fromScreen(person(const Offset(0, .34), .8), g.rig, g.time);
      g.setTrigger(true);
      run(g, .05);
      expect(g.bodyHp, GameEngine.targetHp - 320);
      expect(g.headshots, 1);
      expect(g.drain().any((e) => e.type == GameEventType.headshot), isTrue);
    });

    test('changement d\'arme : interrompt le rechargement et garde les munitions', () {
      final g = game(WeaponId.rifle)..setTrigger(true);
      run(g, .5);
      g.setTrigger(false);
      final left = g.ammo.mag;
      g
        ..startReload()
        ..nextWeapon();
      run(g, .7);
      expect(g.ammo.id, WeaponId.pistol);
      g.nextWeapon();
      run(g, .7);
      expect((g.ammo.id, g.ammo.mag), (WeaponId.rifle, left));
    });

    test('toutes les images d\'arme demandées existent dans la liste rendue', () {
      final allowed = {
        'hip_0', 'hip_f1', 'hip_f2', 'hip_f3', 'ads_t1', 'ads_t2', 'ads_t3', 'ads_0', 'ads_f1', 'ads_f2', //
        for (var i = 0; i < 18; i++) 'rel_${'$i'.padLeft(2, '0')}',
      };
      for (final w in WeaponId.values) {
        final g = game(w);
        final seen = <String>{};
        var i = 0;
        run(g, 14, each: () {
          if (++i % 90 == 0) g.toggleAim();
          if (i % 7 == 0) g.setTrigger(i % 14 == 0);
          if (!g.scoped) seen.add(g.weaponFrame);
        });
        final ok = {
          ...allowed.where((f) => !w.spec.scoped || f != 'ads_0' && !f.startsWith('ads_f')),
          if (w.spec.boltTime > 0) for (var i = 0; i < 4; i++) 'bolt_$i',
        };
        expect(seen.difference(ok), isEmpty, reason: '$w');
      }
    });
  });

  group('santé', () {
    test('régénération après un délai, mort et réapparition en duel', () {
      final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle, seed: 1)..hurt(200);
      run(g, 2);
      expect(g.hp, 300);
      run(g, 4);
      expect(g.hp, greaterThan(320));
      g.hurt(600);
      expect(g.alive, isFalse);
      g.hurt(100);
      expect(g.deaths, 1);
      g.setTrigger(true);
      final s = g.shots;
      run(g, 2);
      expect(g.shots, s, reason: 'un joueur éliminé ne tire pas');
      run(g, 3.5);
      expect((g.alive, g.hp), (true, 500.0));
    });

    test('indicateur : un tir venu de la droite s\'affiche à droite', () {
      final g = GameEngine(mode: GameMode.duel, primary: WeaponId.rifle)..hurt(10, from: const V3(5, 0, 0));
      expect(g.hurtFrom, closeTo(math.pi / 2, .01));
    });
  });

  group('survie', () {
    test('un joueur immobile finit par perdre ; la partie se termine proprement', () {
      final g = GameEngine(mode: GameMode.survival, primary: WeaponId.rifle, seed: 3);
      run(g, 240);
      expect(g.over, isTrue);
      expect(g.wave, greaterThanOrEqualTo(1));
      expect(g.drain().last.type, GameEventType.ended);
    });

    /// Joueur automatique : se tourne vers le drone le plus proche, vise, tire, ramasse, recharge.
    (int, int) bot(int seed, {double skill = 1}) {
      final g = GameEngine(mode: GameMode.survival, primary: WeaponId.rifle, seed: seed);
      final r = math.Random(seed);
      var rig = CameraRig.level;
      var i = 0;
      run(g, 600, each: () {
        if (g.over) return;
        i++;
        final targets = g.drones.where((d) => d.alive).toList()..sort((a, b) => a.distance.compareTo(b.distance));
        final goal = targets.isNotEmpty ? targets.first.pos : g.pickups.isNotEmpty ? g.pickups.first.pos : null;
        if (goal != null) {
          final f = goal.normalized, right = f.cross(V3.up).normalized;
          rig = CameraRig.blend(rig, CameraRig(right: right, up: right.cross(f), forward: (f + right * ((r.nextDouble() - .5) * .05)).normalized), .10 * skill);
        }
        g.moving = .35;
        g.updateCamera(rig, 1 / 60);
        final onTarget = targets.isNotEmpty && g.locked;
        g.setTrigger(onTarget && i % 24 < 14);
        if (g.ammo.mag == 0) g.startReload();
        if (!g.aiming && targets.isNotEmpty && g.reload == null) g.toggleAim();
      });
      return (g.wave, g.kills);
    }

    test('équilibrage : un joueur correct passe plusieurs vagues sans être invincible', () {
      final results = [for (var s = 1; s <= 6; s++) bot(s)];
      // ignore: avoid_print
      print('vagues, drones détruits : $results');
      final waves = results.map((e) => e.$1).toList()..sort();
      expect(waves[3], inInclusiveRange(4, 16));
    });

    test('grenade : explose et détruit un groupe', () {
      final g = GameEngine(mode: GameMode.survival, primary: WeaponId.rifle, seed: 2);
      for (var i = 0; i < 3; i++) {
        g.spawn(DroneKind.striker, yaw: -.1 + i * .1, distance: 7).pos = V3(-.8 + i * .8, 7, -.6);
      }
      g.throwGrenade();
      run(g, 1.8);
      expect(g.kills, greaterThanOrEqualTo(2));
      expect(g.drain().where((e) => e.type == GameEventType.explosion), isNotEmpty);
    });

    test('munitions : regarder la caisse la ramasse', () {
      final g = GameEngine(mode: GameMode.survival, primary: WeaponId.rifle, seed: 2)..dropPickup(PickupKind.ammo);
      final p = g.pickups.single.pos.normalized, right = p.cross(V3.up).normalized;
      g.updateCamera(CameraRig(right: right, up: right.cross(p), forward: p), 0);
      final before = g.ammo.spare;
      run(g, 1);
      expect(g.pickups, isEmpty);
      expect(g.ammo.spare, before + 2);
    });

    test('image du drone : de face quand il fonce sur nous', () {
      final d = Drone(id: 1, kind: DroneKind.striker, pos: const V3(0, 8, 0), rng: math.Random(1));
      expect(d.facing(CameraRig.level.right).$1, 0);
      d.vel = const V3(3, 0, 0);
      final (i, mirrored) = d.facing(CameraRig.level.right);
      expect(i, greaterThan(0));
      expect(mirrored, isTrue, reason: 'il part à droite');
    });
  });

  group('couleur des vêtements', () {
    /// Image NV21 unie, avec un buste coloré au centre.
    Uint8List image(int w, int h, Rect torso, (int, int, int) yuv) {
      final b = Uint8List(w * h * 3 ~/ 2)..fillRange(0, w * h, 150)..fillRange(w * h, w * h * 3 ~/ 2, 128);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (!torso.contains(Offset(x + .5, y + .5))) continue;
          b[y * w + x] = yuv.$1;
          final uv = w * h + (y >> 1) * w + (x & ~1);
          b[uv] = yuv.$3;
          b[uv + 1] = yuv.$2;
        }
      }
      return b;
    }

    const red = (90, 105, 200), blue = (60, 190, 110), black = (25, 128, 128);
    const torso = Rect.fromLTWH(100, 60, 60, 80);
    List<double> sig((int, int, int) c) => ClothesSignature.fromNv21(image(320, 240, torso, c), 320, 240, 320, torso, 0)!;

    test('rouge, bleu et noir sont distingués, même avec moins de lumière', () {
      final known = {'rouge': sig(red), 'bleu': sig(blue), 'noir': sig(black)};
      expect(ClothesSignature.bestMatch(sig((60, 110, 185)), known), 'rouge');
      expect(ClothesSignature.bestMatch(sig((40, 180, 115)), known), 'bleu');
      expect(ClothesSignature.bestMatch(sig((40, 127, 129)), known), 'noir');
      expect(ClothesSignature.similarity(sig(red), sig(blue)), lessThan(.2));
    });

    test('capteur tourné de 180° : on lit bien le buste et pas le fond', () {
      final raw = image(320, 240, torso, red);
      final upright = Rect.fromLTRB(319 - torso.right, 239 - torso.bottom, 319 - torso.left, 239 - torso.top);
      expect(ClothesSignature.similarity(ClothesSignature.fromNv21(raw, 320, 240, 320, upright, 180)!, sig(red)), greaterThan(.9));
    });
  });
}
