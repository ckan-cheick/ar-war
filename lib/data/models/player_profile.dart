import 'dart:math' as math;

import 'package:ar_war/features/game/engine/weapon_spec.dart';

/// Profil local du joueur : nom, arme, expérience et records.
class PlayerProfile {
  PlayerProfile({this.name = 'Soldat', this.weapon = WeaponId.rifle, this.xp = 0, this.kills = 0, this.matches = 0, this.wins = 0, this.headshots = 0, this.bestWave = 0, this.bestScore = 0});

  String name;
  WeaponId weapon;
  int xp, kills, matches, wins, headshots, bestWave, bestScore;

  static const _ranks = ['Recrue', 'Soldat', 'Caporal', 'Sergent', 'Adjudant', 'Lieutenant', 'Capitaine', 'Commandant', 'Colonel', 'Général'];

  int get level => math.sqrt(xp / 180).floor() + 1;
  String get rank => _ranks[((level - 1) ~/ 3).clamp(0, _ranks.length - 1)];
  int _floor(int l) => (l - 1) * (l - 1) * 180;

  /// Progression vers le niveau suivant, de 0 à 1.
  double get progress => (xp - _floor(level)) / (_floor(level + 1) - _floor(level));
  int get xpToNext => _floor(level + 1) - xp;

  Map<String, dynamic> toJson() => {'name': name, 'weapon': weapon.name, 'xp': xp, 'kills': kills, 'matches': matches, 'wins': wins, 'headshots': headshots, 'bestWave': bestWave, 'bestScore': bestScore};

  factory PlayerProfile.fromJson(Map<dynamic, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return PlayerProfile(
      name: j['name'] as String? ?? 'Soldat',
      weapon: WeaponId.values.asNameMap()[j['weapon']] ?? WeaponId.rifle,
      xp: n('xp'), kills: n('kills'), matches: n('matches'), wins: n('wins'), headshots: n('headshots'), bestWave: n('bestWave'), bestScore: n('bestScore'),
    );
  }
}
