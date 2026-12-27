import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _result = MatchResult(mode: GameMode.survival, weapon: WeaponId.rifle, won: true, score: 4250, kills: 23, deaths: 1, headshots: 6, accuracy: .47, wave: 6, seconds: 312, xpBefore: 900, xpGained: 1174, record: true);

void main() {
  setUpAll(bootServices);

  final screens = <String, (String, Object?)>{
    'securite': (AppRoutes.safety, null),
    'menu': (AppRoutes.lobby, null),
    'arsenal': (AppRoutes.arsenal, null),
    'reglages': (AppRoutes.gameSettings, null),
    'multijoueur': (AppRoutes.multiplayer, null),
    'resultat': (AppRoutes.result, _result),
  };
  // Téléphone courant, petit téléphone 16/9 avec texte agrandi, tablette. Un débordement fait échouer le test.
  const sizes = {'tel': (Size(844, 390), 1.0), 'petit-texte-grand': (Size(640, 360), 1.4), 'tablette': (Size(1180, 820), 1.0)};

  for (final s in screens.entries) {
    for (final d in sizes.entries) {
      testWidgets('${s.key} ${d.key}', (t) async {
        await openApp(t, s.value.$1, arguments: s.value.$2, size: d.value.$1, scale: d.value.$2);
        await shot(t, '${s.key}_${d.key}');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      });
    }
  }

  for (final (route, name) in const [(AppRoutes.room, 'salon'), (AppRoutes.scan, 'scan')]) {
    testWidgets('$name à trois joueurs, vu par l\'hôte', (t) async {
      late NetSession host;
      await t.runAsync(() async => host = await NetSession.host('Awa', port: 0, beacon: false));
      host.players['a'] = NetPlayer(id: 'a', name: 'Moussa');
      host.players['b'] = NetPlayer(id: 'b', name: 'Fatou')..team = 1;
      host.setRules(const MatchRules(teams: true));
      await openApp(t, route, arguments: host, size: const Size(844, 390));
      expect(find.text('Moussa'), findsOneWidget);
      await shot(t, '${name}_tel');
      await t.pumpWidget(const SizedBox());
      await t.runAsync(host.close);
      await t.pump(const Duration(seconds: 3));
    });
  }

  test('l\'expérience fait monter le niveau et le grade', () {
    resetServices();
    final repo = ProfileRepository.instance;
    repo.edit((p) => p.xp = 0);
    expect(repo.profile.value.level, 1);
    expect(repo.profile.value.rank, 'Recrue');
    repo.edit((p) => p.xp = 180 * 9);
    expect(repo.profile.value.level, 4);
    expect(repo.profile.value.rank, 'Soldat');
    expect(repo.profile.value.progress, 0);
  });
}
