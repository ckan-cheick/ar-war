import 'dart:io';

import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/features/game/screens/result_screen.dart';
import 'package:ar_war/features/multiplayer/screens/room_screen.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'harness.dart';

/// Duel complet : l'hôte joue dans la vraie interface, l'invité est un second joueur relié par de vraies connexions réseau.
void main() {
  setUpAll(bootServices);

  testWidgets('salon, tirs dans les deux sens, mort, retour, victoire, revanche', (t) async {
    late NetSession host, guest;
    await t.runAsync(() async {
      host = await NetSession.host('Awa', port: 0, beacon: false);
      guest = await NetSession.join(InternetAddress.loopbackIPv4, 'Moussa', port: host.boundPort);
    });
    var guestHp = 500.0;
    final sub = guest.events.listen((e) {
      if (e is! NetHit) return;
      guestHp -= e.damage;
      if (guestHp <= 0) {
        guest.reportDeath(e.from.id, head: e.head);
        guestHp = 500;
        guest.reportHealth(500, alive: true);
      }
    });
    host.setRules(const MatchRules(scoreLimit: 2));

    await openApp(t, AppRoutes.room, arguments: host, size: const Size(844, 390));
    expect(find.text('Moussa'), findsOneWidget);
    await t.tap(find.text('Lancer la partie'));
    await settle(t);
    final c = Get.find<GameController>();
    for (var i = 0; i < 80 && !c.ready.value; i++) {
      await settle(t, rounds: 1);
    }
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(guest.phase, NetPhase.playing);

    // L'invité touche l'hôte, puis l'élimine : l'hôte tombe et revient cinq secondes plus tard.
    guest.sendHit(host.myId, 100, head: false);
    await settle(t, rounds: 2);
    expect(c.engine.hp, lessThan(500));
    guest.sendHit(host.myId, 480, head: true);
    await settle(t, rounds: 2);
    expect(c.engine.alive, isFalse);
    expect(find.text('par Moussa'), findsOneWidget);
    await shot(t, 'duel_elimine');
    for (var i = 0; i < 130; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await settle(t, rounds: 2);
    expect(c.engine.alive, isTrue);
    expect(host.players[guest.myId]!.kills, 1);

    // L'hôte tire sur la personne au centre jusqu'aux deux éliminations qui font gagner.
    final feu = await t.startGesture(t.getCenter(find.text('FEU')));
    var captured = false;
    for (var i = 0; i < 400 && host.phase == NetPhase.playing; i++) {
      final g = c.engine;
      g.body = BodyTarget.fromScreen(const {
        Joint.leftShoulder: Offset(-.07, -.12), Joint.rightShoulder: Offset(.07, -.12), Joint.leftHip: Offset(-.05, .08), Joint.rightHip: Offset(.05, .08), Joint.nose: Offset(0, -.2),
      }, g.rig, g.time);
      if (g.ammo.mag == 0) g.ammo.mag = 30;
      await t.pump(const Duration(milliseconds: 40));
      if (i % 3 == 0) await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      if (!captured && c.feed.length > 1) {
        captured = true;
        await shot(t, 'duel_combat');
      }
    }
    await feu.up();
    expect(host.phase, NetPhase.ended);
    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await settle(t);
    expect(find.byType(ResultScreen), findsOneWidget);
    expect(find.text('VICTOIRE'), findsOneWidget);
    expect(guest.phase, NetPhase.ended);
    expect(guest.won, isFalse);
    await shot(t, 'duel_victoire');

    // Revanche : retour au salon, l'invité est toujours là.
    await t.tap(find.text('Retour au salon'));
    await settle(t);
    expect(find.byType(RoomScreen), findsOneWidget);
    expect(guest.phase, NetPhase.lobby);

    await t.pumpWidget(const SizedBox());
    await t.runAsync(() async {
      await sub.cancel();
      await guest.close();
      await host.close();
    });
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('série de trois : le drone de l\'adversaire arrive ici, puis le nôtre part chez lui', (t) async {
    late NetSession host, guest;
    await t.runAsync(() async {
      host = await NetSession.host('Awa', port: 0, beacon: false);
      guest = await NetSession.join(InternetAddress.loopbackIPv4, 'Moussa', port: host.boundPort);
    });
    final sent = <NetEvent>[];
    final sub = guest.events.listen(sent.add);
    host.setRules(const MatchRules(scoreLimit: 0));
    await openApp(t, AppRoutes.room, arguments: host, size: const Size(780, 360));
    await t.tap(find.text('Lancer la partie'));
    await settle(t);
    final c = Get.find<GameController>(), g = c.engine;
    for (var i = 0; i < 80 && !c.ready.value; i++) {
      await settle(t, rounds: 1);
    }
    Future<void> run(double seconds) async {
      for (var i = 0; i < seconds * 20; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await settle(t, rounds: 1);
    }

    await run(4);
    for (var i = 0; i < 3; i++) {
      guest.sendHit(host.myId, 500, head: false);
      await settle(t, rounds: 1);
      expect(g.alive, isFalse);
      expect(g.drones, isEmpty);
      await run(5.2);
    }
    expect(host.players[guest.myId]!.streak, 3);
    expect(g.drones.single.ownerName, 'Moussa');
    await shot(t, 'duel_drone');

    // À notre tour : trois éliminations, puis la frappe et le brouillage chez l'autre.
    for (var i = 0; i < 2; i++) {
      guest.reportDeath(host.myId, head: false);
    }
    await run(.2);
    expect(find.text('DRONE DANS 1'), findsOneWidget);
    guest.reportDeath(host.myId, head: false);
    await run(.2);
    expect(sent.whereType<NetStreak>().last.onMe, isTrue);
    expect(find.text('3 DE SUITE : DRONE'), findsOneWidget);
    await shot(t, 'duel_recompense');

    // L'adversaire se cache : le nuage se pose là où on le voit. Puis il nous éblouit.
    guest.sendSmoke();
    await settle(t, rounds: 1);
    guest.sendFlash(host.myId, 1);
    await settle(t, rounds: 1);
    expect(g.blind, greaterThan(1));

    await t.pumpWidget(const SizedBox());
    await t.runAsync(() async {
      await sub.cancel();
      await guest.close();
      await host.close();
    });
    await t.pump(const Duration(seconds: 5));
  });
}
