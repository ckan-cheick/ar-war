import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';

/// Bilan d'une partie, transmis à l'écran de résultat.
class MatchResult {
  const MatchResult({required this.mode, required this.weapon, required this.won, required this.score, required this.kills, required this.deaths, required this.headshots,
    required this.accuracy, required this.wave, required this.seconds, required this.xpBefore, required this.xpGained, this.ranking = const [], this.session, this.record = false});

  final GameMode mode;
  final WeaponId weapon;
  final bool won, record;
  final int score, kills, deaths, headshots, wave, xpBefore, xpGained;
  final double accuracy, seconds;
  final List<NetPlayer> ranking;
  final NetSession? session;

  static int xpFor(GameEngine g, {required bool won}) => (g.kills * 40 + g.headshots * 12 + g.wave * 30 + (won ? 200 : 40) + g.damageDealt * .04).round();
}

/// Paramètres de lancement d'une partie.
class MatchSetup {
  const MatchSetup({required this.mode, required this.weapon, this.session});
  final GameMode mode;
  final WeaponId weapon;
  final NetSession? session;
}
