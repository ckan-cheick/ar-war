/// Récompenses des séries : éliminations d'affilée sans mourir. Les seuils se règlent uniquement ici.
enum StreakKind {
  /// Un drone de combat attaque l'adversaire, dans sa pièce à lui.
  drone(3, 'DRONE'),

  /// L'écran des adversaires est brouillé quelques secondes.
  jam(5, 'BROUILLAGE'),

  /// Cinq bombes tombent autour des adversaires, après un avertissement.
  strike(7, 'FRAPPE AÉRIENNE');

  const StreakKind(this.kills, this.label);
  final int kills;
  final String label;

  /// Après la dernière récompense, le compte repart : 10 vaut 3, 12 vaut 5…
  static int _step(int streak) => streak <= 0 ? 0 : (streak - 1) % strike.kills + 1;

  /// Récompense gagnée exactement à cette série, s'il y en a une.
  static StreakKind? at(int streak) => values.where((k) => k.kills == _step(streak)).firstOrNull;

  /// Prochaine récompense, et combien d'éliminations il manque.
  static (StreakKind, int) next(int streak) {
    final n = _step(streak) % strike.kills, k = values.firstWhere((k) => k.kills > n);
    return (k, k.kills - n);
  }
}
