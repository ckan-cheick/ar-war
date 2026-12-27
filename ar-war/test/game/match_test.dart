import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/screens/result_screen.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'harness.dart';

/// Partie réelle lancée dans l'interface complète (sans caméra : décor virtuel).
Future<GameController> _start(WidgetTester t, GameMode mode, WeaponId w, {Size size = const Size(844, 390)}) async {
  await openApp(t, AppRoutes.game, arguments: MatchSetup(mode: mode, weapon: w), size: size);
  final c = Get.find<GameController>();
  for (var i = 0; i < 80 && !c.ready.value; i++) {
    await settle(t, rounds: 1);
  }
  expect(c.loadError.value, isNull);
  expect(c.ready.value, isTrue);
  for (var i = 0; i < 80; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  return c;
}

Future<void> _run(WidgetTester t, double seconds) async {
  for (var i = 0; i < seconds * 25; i++) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 5));
}

/// Silhouette debout au centre, comme la renverrait la détection.
BodyTarget _person(GameEngine g) => BodyTarget.fromScreen(const {
      Joint.leftShoulder: Offset(-.07, -.12), Joint.rightShoulder: Offset(.07, -.12), Joint.leftHip: Offset(-.05, .08), Joint.rightHip: Offset(.05, .08),
      Joint.nose: Offset(0, -.2), Joint.leftKnee: Offset(-.05, .22), Joint.rightKnee: Offset(.05, .22), Joint.leftAnkle: Offset(-.05, .36), Joint.rightAnkle: Offset(.05, .36),
    }, g.rig, g.time);

void main() {
  setUpAll(bootServices);

  for (final w in WeaponId.values) {
    testWidgets('survie avec ${w.name} : hanche, visée, tir, rechargement', (t) async {
      final c = await _start(t, GameMode.survival, w);
      final g = c.engine;
      for (final (kind, yaw, dist) in [(DroneKind.scout, -.22, 3.2), (DroneKind.striker, .16, 4.2), (DroneKind.heavy, .02, 6.5)]) {
        g.spawn(kind, yaw: yaw, distance: dist);
      }
      await _run(t, .6);
      await shot(t, 'jeu_${w.name}_hanche');

      await t.tap(find.text('VISER'));
      await _run(t, .7);
      expect(g.aim, greaterThan(.9));
      await shot(t, 'jeu_${w.name}_visee');

      final feu = await t.startGesture(t.getCenter(find.text('FEU')));
      await t.pump(const Duration(milliseconds: 20));
      await t.pump(const Duration(milliseconds: 20));
      await shot(t, 'jeu_${w.name}_tir');
      await _run(t, .5);
      await feu.up();
      expect(g.shots, greaterThan(0));

      await t.tap(find.text('VISER'));
      await _run(t, .3);
      g.startReload();
      await _run(t, g.spec.reloadTime * .4);
      expect(g.reload, isNotNull);
      await shot(t, 'jeu_${w.name}_recharge');
      await _end(t);
    });
  }

  testWidgets('cible libre : la personne visée perd sa vie et compte comme élimination', (t) async {
    final c = await _start(t, GameMode.training, WeaponId.rifle);
    final g = c.engine;
    final feu = await t.startGesture(t.getCenter(find.text('FEU')));
    var captured = false;
    for (var i = 0; i < 160 && g.kills == 0; i++) {
      g.body = _person(g);
      if (g.ammo.mag == 0) g.ammo.mag = 30;
      await t.pump(const Duration(milliseconds: 40));
      if (g.kills == 0) expect(g.trigger, isTrue, reason: 'le doigt est toujours sur FEU');
      if (!captured && g.hits > 6 && g.floater != null) {
        captured = true;
        await shot(t, 'jeu_cible');
      }
    }
    await feu.up();
    expect(g.kills, 1);
    await _end(t);
  });

  testWidgets('blessé, pause, puis fin de partie avec écran de résultat', (t) async {
    final c = await _start(t, GameMode.survival, WeaponId.rifle);
    final g = c.engine;
    g.hurt(380, from: const V3(2, 2, 1.4));
    await _run(t, .2);
    await shot(t, 'jeu_blesse');

    await t.tap(find.bySemanticsLabel('Pause'));
    await _run(t, .2);
    expect(g.paused, isTrue);
    final frozen = g.time;
    await _run(t, 1);
    expect(g.time, frozen);
    await shot(t, 'jeu_pause');
    await t.tap(find.text('Reprendre'));
    await _run(t, .2);
    expect(g.paused, isFalse);

    // Un appel arrive : la partie se fige ET le menu s'affiche.
    c.didChangeAppLifecycleState(AppLifecycleState.inactive);
    await _run(t, .2);
    expect(g.paused, isTrue);
    await t.tap(find.text('Reprendre'));
    await _run(t, .2);
    expect(g.paused, isFalse);

    // Mort le doigt sur la détente : relâcher ensuite ne doit rien casser.
    final feu = await t.startGesture(t.getCenter(find.text('FEU')));
    await _run(t, .1);
    g.hurt(900);
    await _run(t, .2);
    await feu.up();
    await _run(t, 4);
    await settle(t);
    expect(find.byType(ResultScreen), findsOneWidget);
    await _end(t);
  });

  testWidgets('avec la caméra, l\'interface n\'est pas redessinée à chaque image', (t) async {
    final c = await _start(t, GameMode.training, WeaponId.rifle);
    c.camera.state.value = CameraState.live;
    await _run(t, .5);
    var texts = 0;
    debugOnProfilePaint = (o) {
      if (o is RenderParagraph) texts++;
    };
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    debugOnProfilePaint = null;
    // Le chronomètre change une fois par seconde : quelques textes, pas des centaines.
    expect(texts, lessThan(60));
    await _end(t);
  });

  testWidgets('explosion de grenade et petit écran', (t) async {
    final c = await _start(t, GameMode.survival, WeaponId.pistol, size: const Size(640, 360));
    final g = c.engine;
    c.drag(const Offset(0, 140), 360);
    await _run(t, .2);
    g.throwGrenade();
    for (var i = 0; i < 90 && !g.effects.any((e) => e.kind == EffectKind.explosion && e.t > .2); i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    expect(g.effects.any((e) => e.kind == EffectKind.explosion), isTrue);
    await shot(t, 'jeu_grenade');
    await _end(t);
  });
}
