import 'dart:io';
import 'dart:math' as math;

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/streak.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nouveautés de la 1.8 : fusil à pompe, mitraillette, grenades spéciales et séries d'éliminations.
BodyTarget _person(double yaw, double d, double time) {
  V3 at(double side, double z) => (direction(yaw, 0) * d + V3(math.cos(yaw), -math.sin(yaw), 0) * side + V3(0, 0, z)).normalized;
  return BodyTarget(time: time, rays: {
    Joint.nose: at(0, .10), Joint.leftShoulder: at(-.18, -.12), Joint.rightShoulder: at(.18, -.12), Joint.leftHip: at(-.12, -.62), Joint.rightHip: at(.12, -.62), //
  });
}

CameraRig _look(double yaw, [double pitch = -.08]) {
  final f = direction(yaw, pitch), r = f.cross(V3.up).normalized;
  return CameraRig(right: r, up: r.cross(f), forward: f, focal: 1.67);
}

GameEngine _duel([WeaponId w = WeaponId.rifle, int seed = 1]) => GameEngine(mode: GameMode.duel, primary: w, seed: seed)..updateCamera(_look(0), 0);

void _run(GameEngine g, double seconds, [List<GameEvent>? into]) {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    g.tick(1 / 60);
    into?.addAll(g.drain());
  }
}

/// Un tir visé sur une personne à [d] mètres : dégâts envoyés, et nombre de touches annoncées.
(double, int) _shoot(WeaponId w, double d, int seed) {
  final g = _duel(w, seed)
    ..aim = 1
    ..aiming = true;
  g.body = _person(0, d, 0);
  g
    ..setTrigger(true)
    ..tick(1 / 60);
  final hits = g.drain().where((e) => e.type == GameEventType.outgoingHit).toList();
  return (hits.fold(0, (s, e) => s + e.amount), hits.length);
}

Future<void> _until(bool Function() ok) async {
  final end = DateTime.now().add(const Duration(seconds: 6));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('condition jamais remplie');
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  test('fusil à pompe : dévastateur de près, faible de loin, une seule touche par cartouche', () {
    double mean(WeaponId w, double d) => [for (var s = 0; s < 40; s++) _shoot(w, d, s).$1].reduce((a, b) => a + b) / 40;
    final near = mean(WeaponId.shotgun, 1.5), mid = mean(WeaponId.shotgun, 4), far = mean(WeaponId.shotgun, 9);
    // ignore: avoid_print
    print('pompe : ${near.round()} à 1,5 m, ${mid.round()} à 4 m, ${far.round()} à 9 m');
    expect(near, inInclusiveRange(167, 249), reason: "trois cartouches pour éliminer quelqu'un");
    expect(mid, lessThan(near));
    expect(far, lessThan(near * .45));
    expect([for (var s = 0; s < 40; s++) _shoot(WeaponId.shotgun, 2, s).$2].every((n) => n == 1), isTrue);
  });

  test('fusil à pompe : pompe entre deux tirs, douille rouge, un seul bruit d\'impact dans le mur', () {
    final g = _duel(WeaponId.shotgun)..setTrigger(true);
    final events = <GameEvent>[];
    _run(g, .1, events);
    g.setTrigger(false);
    expect(g.effects.where((e) => e.kind == EffectKind.hole), hasLength(8));
    expect(events.where((e) => e.type == GameEventType.impact), hasLength(1));
    var pumped = false;
    for (var i = 0; i < 40; i++) {
      g.tick(1 / 60);
      pumped |= g.weaponFrame.startsWith('bolt_');
    }
    expect(pumped, isTrue);
    expect(g.shells.single.hull, isTrue);
    expect(g.effects.length, lessThan(80), reason: 'le téléphone doit rester fluide');
  });

  test('tir de pompe rattrapé après coup : une touche, et les trous de ces plombs s\'effacent', () {
    final g = _duel(WeaponId.shotgun)..aim = 1;
    g
      ..aiming = true
      ..setTrigger(true)
      ..tick(1 / 60)
      ..setTrigger(false);
    final at = g.time;
    g.tick(1 / 60);
    g.body = _person(0, 2, at);
    expect((g.hits, g.lateHits), (1, 1));
    expect(g.effects.where((e) => e.kind == EffectKind.hole).length, lessThan(8));
  });

  test('mitraillette : la plus rapide, vide son chargeur en un peu plus de deux secondes', () {
    final g = _duel(WeaponId.smg)..setTrigger(true);
    _run(g, 2.4);
    expect(g.shots, 32);
  });

  test('grenade aveuglante : éblouit l\'adversaire et les drones, sans blesser', () {
    final g = _duel()..grenade = GrenadeKind.flash;
    g.body = _person(0, 4, 0);
    final events = <GameEvent>[];
    g.throwGrenade();
    _run(g, 1.6, events);
    expect(g.stock[GrenadeKind.flash], 0);
    expect(events.where((e) => e.type == GameEventType.outgoingFlash).single.amount, greaterThan(.6));
    expect(events.where((e) => e.type == GameEventType.outgoingHit), isEmpty);

    final s = GameEngine(mode: GameMode.survival, primary: WeaponId.rifle, seed: 2)
      ..updateCamera(_look(0), 0)
      ..grenade = GrenadeKind.flash;
    final d = s.spawn(DroneKind.heavy, yaw: 0, distance: 5);
    s.throwGrenade();
    _run(s, 1.5);
    expect(d.stun, greaterThan(2));
    expect(d.hp, d.kind.hp);
  });

  test('ébloui : l\'écran blanchit puis revient en moins de quatre secondes', () {
    final g = _duel()..blinded(1, name: 'Awa');
    expect(g.blind, greaterThan(3));
    _run(g, 3.9);
    expect(g.blind, 0);
  });

  test('fumigène : cache la personne au viseur, laisse passer les balles, puis se dissipe', () {
    final g = _duel();
    void see() => g.body = _person(0, 4, g.time);
    see();
    g.tick(1 / 60);
    expect(g.locked, isTrue);
    g.addCloud(const V3(0, 3.6, -.3));
    for (var i = 0; i < 90; i++) {
      see();
      g.tick(1 / 60);
    }
    expect(g.locked, isFalse);
    expect(g.veiled(direction(1.2, 0)), isFalse);
    _run(g, SmokeCloud.life);
    expect(g.clouds, isEmpty);

    final t = _duel()..grenade = GrenadeKind.smoke;
    final events = <GameEvent>[];
    t.throwGrenade();
    _run(t, 1.5, events);
    expect(t.clouds, hasLength(1));
    expect(events.where((e) => e.type == GameEventType.outgoingSmoke), hasLength(1));
  });

  test('changer de grenade : saute les sortes épuisées, et lancer sans stock passe à la suivante', () {
    final g = _duel();
    g.stock[GrenadeKind.flash] = 0;
    g.nextGrenade();
    expect(g.grenade, GrenadeKind.smoke);
    g.throwGrenade();
    expect(g.stock[GrenadeKind.smoke], 0);
    g.throwGrenade();
    expect((g.grenade, g.grenades), (GrenadeKind.frag, 1));
  });

  test('séries : récompense à 3, 5 et 7, puis le compte repart', () {
    expect([for (var i = 0; i <= 14; i++) StreakKind.at(i)?.kills], [null, null, null, 3, null, 5, null, 7, null, null, 3, null, 5, null, 7]);
    expect(StreakKind.next(0), (StreakKind.drone, 3));
    expect(StreakKind.next(4), (StreakKind.jam, 1));
    expect(StreakKind.next(7), (StreakKind.drone, 3));
  });

  test('drone adverse : attaque, repart de lui-même, et l\'abattre ne compte pas comme une élimination', () {
    final g = _duel()..receiveStreak(StreakKind.drone, by: 'x', name: 'Awa');
    g.tick(1 / 60);
    final d = g.drones.single;
    expect((d.kind, d.ownerName), (DroneKind.striker, 'Awa'));
    _run(g, 14);
    expect(g.hp, lessThan(500));
    expect((g.lastBy, g.lastByStreak), ('x', true));
    _run(g, 20);
    expect(g.drones, isEmpty, reason: 'parti au bout de ${GameEngine.droneStay} s');

    final k = _duel(WeaponId.sniper)..receiveStreak(StreakKind.drone, by: 'x', name: 'Awa');
    k.tick(1 / 60);
    for (var i = 0; i < 400 && k.drones.any((d) => d.alive); i++) {
      final p = k.drones.first.pos.normalized;
      k
        ..updateCamera(_look(math.atan2(p.x, p.y), math.asin(p.z)), 0)
        ..recoil = Offset.zero
        ..aim = 1
        ..setTrigger(i.isEven)
        ..tick(1 / 60);
    }
    expect(k.drones.where((d) => d.alive), isEmpty);
    expect((k.kills, k.streak), (0, 0));
  });

  test('frappe aérienne : tue debout, supportable le téléphone vers le sol', () {
    double after(double pitch) {
      final g = _duel()..receiveStreak(StreakKind.strike, by: 'x', name: 'Awa');
      g.updateCamera(_look(0, pitch), 0);
      _run(g, GameEngine.strikeWarning - .2);
      expect(g.hp, 500, reason: 'le temps de se protéger');
      _run(g, 2.4);
      expect(g.underStrike, isFalse);
      return g.alive ? g.hp : 0;
    }

    expect(after(-.1), 0);
    expect(after(-1.1), greaterThan(350));
  });

  test('récompense reçue à terre : elle attend le retour en jeu', () {
    final g = _duel()..hurt(900, by: 'x');
    g
      ..drain()
      ..receiveStreak(StreakKind.jam, by: 'x', name: 'Awa');
    _run(g, 3);
    expect(g.jammed, 0);
    _run(g, 2.5);
    expect(g.jammed, greaterThan(4));
    _run(g, 6);
    expect(g.jammed, 0);
  });

  test('réseau : trois éliminations envoient un drone à l\'adversaire, et la mort remet la série à zéro', () async {
    final h = await NetSession.host('Awa', port: 0, beacon: false);
    final c = await NetSession.join(InternetAddress.loopbackIPv4, 'Moussa', port: h.boundPort);
    addTearDown(() async {
      await c.close();
      await h.close();
    });
    await _until(() => c.players.length == 2);
    h.setRules(const MatchRules(scoreLimit: 0));
    h.startMatch();
    await _until(() => c.phase == NetPhase.playing);
    final atHost = <NetEvent>[], atGuest = <NetEvent>[];
    h.events.listen(atHost.add);
    c.events.listen(atGuest.add);
    Iterable<(StreakKind, bool)> streaks(List<NetEvent> l) => l.whereType<NetStreak>().map((e) => (e.kind, e.onMe));

    // L'invité élimine l'hôte trois fois ; la deuxième mort vient d'un drone et ne compte pas dans la série.
    for (final byStreak in [false, true, false]) {
      h.reportDeath(c.myId, head: false, byStreak: byStreak);
    }
    await _until(() => c.me!.kills == 3);
    expect(c.me!.streak, 2);
    expect(streaks(atHost), isEmpty);
    h.reportDeath(c.myId, head: false);
    await _until(() => streaks(atGuest).isNotEmpty);
    expect(streaks(atHost), [(StreakKind.drone, true)]);
    expect(streaks(atGuest), [(StreakKind.drone, false)]);
    for (var i = 0; i < 4; i++) {
      h.reportDeath(c.myId, head: false);
    }
    await _until(() => streaks(atGuest).length == 3);
    expect(streaks(atHost).map((e) => e.$1), [StreakKind.drone, StreakKind.jam, StreakKind.strike]);

    c.reportDeath('host', head: false);
    await _until(() => c.me!.streak == 0 && c.me!.deaths == 1);

    // Grenades spéciales, dans les deux sens.
    h.sendFlash(c.myId, .8);
    c.sendSmoke();
    await _until(() => atGuest.whereType<NetEffect>().isNotEmpty && atHost.whereType<NetEffect>().isNotEmpty);
    expect(atGuest.whereType<NetEffect>().single.strength, .8);
    expect(atHost.whereType<NetEffect>().single.smoke, isTrue);
  });

  test('réseau en équipes : un coéquipier ne reçoit ni drone, ni brouillage', () async {
    final h = await NetSession.host('Awa', port: 0, beacon: false);
    final c = await NetSession.join(InternetAddress.loopbackIPv4, 'Moussa', port: h.boundPort);
    final d = await NetSession.join(InternetAddress.loopbackIPv4, 'Fanta', port: h.boundPort);
    addTearDown(() async {
      await c.close();
      await d.close();
      await h.close();
    });
    await _until(() => d.players.length == 3 && c.players.length == 3);
    h.setRules(const MatchRules(scoreLimit: 0, teams: true));
    h.players['host']!.team = 0;
    h.players[c.myId]!.team = 0;
    h.players[d.myId]!.team = 1;
    h.startMatch();
    await _until(() => d.phase == NetPhase.playing && c.phase == NetPhase.playing);
    final mate = <NetStreak>[], foe = <NetStreak>[];
    c.events.listen((e) => e is NetStreak ? mate.add(e) : null);
    d.events.listen((e) => e is NetStreak ? foe.add(e) : null);
    for (var i = 0; i < 5; i++) {
      d.reportDeath('host', head: false);
    }
    await _until(() => mate.length == 2 && foe.length == 2);
    expect(mate.any((e) => e.onMe), isFalse);
    expect(foe.every((e) => e.onMe), isTrue);
  });
}
