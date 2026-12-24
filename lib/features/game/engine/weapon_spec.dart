/// Les armes du jeu. L'équilibrage se règle uniquement ici.
enum WeaponId {
  pistol,
  rifle,
  sniper,
  shotgun,
  smg;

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
    this.pellets = 1,
    this.pelletSpread = 0,
    this.flame = .46,
    this.shake = .62,
    this.hole = 1,
    this.shell = .046,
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
  final double boltTime; // culasse ou pompe à manœuvrer entre deux tirs

  /// Plombs par cartouche et gerbe (hauteurs d'écran, sans zoom). [damage] vaut pour UN plomb.
  final int pellets;
  final double pelletSpread;

  /// Aspect : flamme, secousse, taille des trous et longueur de la douille.
  final double flame, shake, hole, shell;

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
    hipSpread: .016, aimSpread: .002, recoil: .018, aimTime: .16, aimZoom: 1.15, falloffStart: 10, flame: .34, shake: .55, shell: .030,
  ),
  WeaponId.rifle: WeaponSpec(
    label: 'KR-7 Harmattan', category: 'Fusil d\'assaut', damage: 28, magazine: 30, spareMags: 3, interval: .092, automatic: true, reloadTime: 2.1,
    hipSpread: .030, aimSpread: .004, recoil: .014, aimTime: .24, aimZoom: 1.3, falloffStart: 18, hole: 1.15,
  ),
  WeaponId.sniper: WeaponSpec(
    label: 'LR-50 Faucon', category: 'Fusil de précision', damage: 160, magazine: 5, spareMags: 3, interval: 1.15, automatic: false, reloadTime: 2.6,
    hipSpread: .070, aimSpread: 0, recoil: .060, aimTime: .32, aimZoom: 3, falloffStart: 60, scoped: true, boltTime: .8, flame: .70, shake: 1, hole: 1.7, shell: .066,
  ),
  WeaponId.shotgun: WeaponSpec(
    label: 'SG-12 Baobab', category: 'Fusil à pompe', damage: 26, magazine: 7, spareMags: 3, interval: .82, automatic: false, reloadTime: 2.4,
    hipSpread: .012, aimSpread: .003, recoil: .046, aimTime: .26, aimZoom: 1.2, falloffStart: 3, boltTime: .62, pellets: 8, pelletSpread: .085, flame: .74, shake: .95, hole: .62, shell: .062,
  ),
  WeaponId.smg: WeaponSpec(
    label: 'MX-9 Mamba', category: 'Mitraillette', damage: 20, magazine: 32, spareMags: 3, interval: .068, automatic: true, reloadTime: 1.8,
    hipSpread: .022, aimSpread: .006, recoil: .010, aimTime: .18, aimZoom: 1.2, falloffStart: 9, flame: .36, shake: .45, hole: .95, shell: .030,
  ),
};
