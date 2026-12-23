/// Les trois armes du jeu. L'équilibrage se règle uniquement ici.
enum WeaponId {
  pistol,
  rifle,
  sniper;

  WeaponSpec get spec => _specs[this]!;
}

class WeaponSpec {
  const WeaponSpec({
    required this.label,
    required this.category,
    required this.damage,
    required this.magazine,
    required this.spareMags,
    required this.interval,
    required this.automatic,
    required this.reloadTime,
    required this.hipSpread,
    required this.aimSpread,
    required this.recoil,
    required this.aimTime,
    required this.aimZoom,
    required this.falloffStart,
    this.scoped = false,
    this.boltTime = 0,
  });

  final String label, category;
  final double damage;
  final int magazine, spareMags;
  final double interval; // secondes entre deux tirs
  final bool automatic;
  final double reloadTime;
  final double hipSpread, aimSpread; // dispersion (hauteurs d'écran)
  final double recoil; // remontée du viseur (hauteurs d'écran)
  final double aimTime;
  final double aimZoom;
  final double falloffStart; // mètres : au-delà, les dégâts baissent
  final bool scoped;
  final double boltTime;

  /// Dégâts selon la distance : 100 % puis baisse progressive jusqu'à 55 %.
  double damageAt(double meters) {
    if (meters <= falloffStart) return damage;
    return damage * (1 - ((meters - falloffStart) / (falloffStart * 2))).clamp(.55, 1.0);
  }

  double get roundsPerMinute => 60 / interval;
}

const _specs = <WeaponId, WeaponSpec>{
  WeaponId.pistol: WeaponSpec(
    label: 'P-17 Sahel', category: 'Pistolet', damage: 25, magazine: 17, spareMags: 3, interval: .14, automatic: false, reloadTime: 1.55,
    hipSpread: .016, aimSpread: .002, recoil: .018, aimTime: .16, aimZoom: 1.15, falloffStart: 10,
  ),
  WeaponId.rifle: WeaponSpec(
    label: 'KR-7 Harmattan', category: 'Fusil d\'assaut', damage: 28, magazine: 30, spareMags: 3, interval: .092, automatic: true, reloadTime: 2.1,
    hipSpread: .030, aimSpread: .004, recoil: .014, aimTime: .24, aimZoom: 1.3, falloffStart: 18,
  ),
  WeaponId.sniper: WeaponSpec(
    label: 'LR-50 Faucon', category: 'Fusil de précision', damage: 160, magazine: 5, spareMags: 3, interval: 1.15, automatic: false, reloadTime: 2.6,
    hipSpread: .070, aimSpread: 0, recoil: .060, aimTime: .32, aimZoom: 3, falloffStart: 60, scoped: true, boltTime: .8,
  ),
};
