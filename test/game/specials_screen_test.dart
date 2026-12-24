import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/streak.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/widgets/vision.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'harness.dart';

Future<GameController> _start(WidgetTester t, GameMode mode) async {
  await openApp(t, AppRoutes.game, arguments: MatchSetup(mode: mode, weapon: WeaponId.rifle), size: const Size(780, 360));
  final c = Get.find<GameController>();
  for (var i = 0; i < 80 && !c.ready.value; i++) {
    await settle(t, rounds: 1);
  }
  expect(c.loadError.value, isNull);
  await _run(t, 4);
  return c;
}

Future<void> _run(WidgetTester t, double seconds) async {
  for (var i = 0; i < seconds * 25; i++) {
    await t.pump(const Duration(milliseconds: 40));
  }
}

BodyTarget _person(GameEngine g) => BodyTarget.fromScreen(const {
      Joint.leftShoulder: Offset(-.27, -.12), Joint.rightShoulder: Offset(-.13, -.12), Joint.leftHip: Offset(-.25, .08), Joint.rightHip: Offset(-.15, .08),
      Joint.nose: Offset(-.2, -.2), Joint.leftKnee: Offset(-.25, .22), Joint.rightKnee: Offset(-.15, .22), Joint.leftAnkle: Offset(-.25, .36), Joint.rightAnkle: Offset(-.15, .36),
    }, g.rig, g.time);

/// Visions, brouillage, éblouissement, fumée et frappe, tels qu'ils s'affichent.
void main() {
  setUpAll(bootServices);

  testWidgets('visions nocturne et thermique, par le bouton', (t) async {
    final c = await _start(t, GameMode.survival);
    final g = c.engine;
    g
      ..spawn(DroneKind.striker, yaw: .2, distance: 4)
      ..spawn(DroneKind.heavy, yaw: -.1, distance: 7);
    await _run(t, .3);
    for (final v in [Vision.night, Vision.thermal]) {
      await t.tap(find.bySemanticsLabel('Changer de vision'));
      await _run(t, .3);
      expect(c.vision.value, v);
      g.body = _person(g);
      await t.pump(const Duration(milliseconds: 20));
      await shot(t, 'vision_${v.name}');
    }
    await t.tap(find.bySemanticsLabel('Changer de vision'));
    await _run(t, .1);
    expect(c.vision.value, Vision.normal);
    expect(find.byType(ColorFiltered), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('grenades spéciales au bouton, puis effets reçus', (t) async {
    final c = await _start(t, GameMode.training);
    final g = c.engine;
    await t.tap(find.bySemanticsLabel(RegExp('^Changer de grenade')));
    await _run(t, .1);
    expect(find.text('AVEUGLANTE'), findsOneWidget);
    await shot(t, 'grenade_aveuglante');
    await t.tap(find.bySemanticsLabel(RegExp('^Changer de grenade')));
    await _run(t, .1);
    await t.tap(find.bySemanticsLabel(RegExp('^Grenade fumigène')));
    await _run(t, 3.4);
    expect(g.clouds, hasLength(1));
    await shot(t, 'fumee');

    g.receiveStreak(StreakKind.jam, by: 'x', name: 'Awa');
    await _run(t, 1);
    await shot(t, 'brouillage');
    expect(find.text('FEU'), findsOneWidget);
    await _run(t, 6);
    g.blinded(1, name: 'Awa');
    await _run(t, 2.4);
    await shot(t, 'eblouissement');
    g.addCloud(const V3(0, 3.5, -.3));
    await _run(t, 2);
    await shot(t, 'fumee_pres');
    g.receiveStreak(StreakKind.strike, by: 'x', name: 'Awa');
    await _run(t, 1);
    await shot(t, 'frappe_alerte');
    await _run(t, 3.5);
    await shot(t, 'frappe');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
