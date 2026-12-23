import 'dart:io';

import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/features/multiplayer/net/room_code.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> until(bool Function() ok) async {
  final end = DateTime.now().add(const Duration(seconds: 6));
  while (!ok()) {
    if (DateTime.now().isAfter(end)) fail('condition jamais remplie');
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

void main() {
  test('code de partie : aller-retour sur les trois plages privées, et erreurs de frappe détectées', () {
    for (final ip in ['192.168.1.27', '192.168.43.1', '192.168.0.255', '10.0.0.4', '10.255.3.9', '172.20.10.2', '100.64.3.7']) {
      expect(RoomCode.decode(RoomCode.encode(ip)!), ip);
    }
    expect(RoomCode.encode('192.168.1.27')!.length, 4);
    expect(RoomCode.decode('zz'), isNull);
    expect(RoomCode.encode('300.1.1.1'), isNull);
    final code = RoomCode.encode('192.168.1.27')!;
    final typo = (code[0] == '2' ? '3' : '2') + code.substring(1);
    expect(RoomCode.decode(typo), isNull);
  });

  Future<(NetSession, NetSession)> pair() async {
    final h = await NetSession.host('Awa', port: 0, beacon: false);
    final c = await NetSession.join(InternetAddress.loopbackIPv4, 'Moussa', port: h.boundPort);
    addTearDown(() async {
      await c.close();
      await h.close();
    });
    await until(() => h.players.length == 2 && c.players.length == 2);
    return (h, c);
  }

  test('duel complet : touches, mort, score, limite atteinte', () async {
    final (h, c) = await pair();
    h.setRules(const MatchRules(minutes: 3, scoreLimit: 2));
    h.startMatch();
    await until(() => c.phase == NetPhase.playing);
    expect(c.rules.scoreLimit, 2);

    final hostEvents = <NetEvent>[], guestEvents = <NetEvent>[];
    h.events.listen(hostEvents.add);
    c.events.listen(guestEvents.add);

    // L'invité tire sur l'hôte et inversement.
    c.sendHit(c.resolveTarget(null)!.id, 50, head: true);
    await until(() => hostEvents.whereType<NetHit>().isNotEmpty);
    final hit = hostEvents.whereType<NetHit>().first;
    expect((hit.from.name, hit.damage, hit.head), ('Moussa', 50.0, true));
    h.sendHit(h.resolveTarget(null)!.id, 25, head: false);
    await until(() => guestEvents.whereType<NetHit>().isNotEmpty);

    c.reportHealth(120, alive: true);
    await until(() => h.players[c.myId]!.hp == 120);

    h.reportDeath(c.myId, head: false);
    await until(() => guestEvents.whereType<NetKill>().isNotEmpty && c.me!.kills == 1);
    expect(h.me!.deaths, 1);
    expect(c.resolveTarget(null), isNull, reason: 'on ne touche pas un joueur déjà éliminé');
    h.reportHealth(500, alive: true);
    await until(() => c.players['host']!.alive);

    h.reportDeath(c.myId, head: true);
    await until(() => c.phase == NetPhase.ended && h.phase == NetPhase.ended);
    expect((c.won, h.won), (true, false));
    h.backToLobby();
    await until(() => c.phase == NetPhase.lobby);
  });

  test('coupure Wi-Fi : l\'invité revient avec le même score', () async {
    final (h, c) = await pair();
    h.startMatch();
    await until(() => c.phase == NetPhase.playing);
    h.reportDeath(c.myId, head: false);
    await until(() => c.me!.kills == 1);
    c.debugCut();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(h.players[c.myId]!.online, isTrue);
    c.reportHealth(77, alive: true); // la nouvelle connexion transporte bien les messages
    await until(() => h.players[c.myId]!.hp == 77);
    expect(h.players.length, 2);
    expect(h.players[c.myId]!.kills, 1);
  });

  test('hôte parti : l\'invité est prévenu', () async {
    final (h, c) = await pair();
    await h.close();
    await until(() => c.phase == NetPhase.closed);
    expect(c.error, isNotNull);
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('trois joueurs : la cible est reconnue à ses vêtements, un coéquipier n\'est jamais blessé', () async {
    final (h, c) = await pair();
    final d = await NetSession.join(InternetAddress.loopbackIPv4, 'Fanta', port: h.boundPort);
    addTearDown(d.close);
    await until(() => h.players.length == 3 && d.players.length == 3);
    expect(h.needsScan, isTrue);
    List<double> sig(int hue) => [for (var i = 0; i < 16; i++) i == hue ? .8 : i == hue + 1 ? .2 : 0];
    h.scanned(c.myId, sig(2));
    h.scanned(d.myId, sig(8));
    expect(h.needsScan, isFalse);
    expect(h.resolveTarget(sig(2))!.name, 'Moussa');
    expect(h.resolveTarget(sig(8))!.name, 'Fanta');
    expect(h.resolveTarget(sig(12)), isNull);
    h.setRules(const MatchRules(teams: true));
    h.setTeam(0);
    h.players[c.myId]!.team = 0;
    h.players[d.myId]!.team = 1;
    expect(h.resolveTarget(sig(8))!.name, 'Fanta');
    h.startMatch();
    await until(() => d.phase == NetPhase.playing);
  });
}
