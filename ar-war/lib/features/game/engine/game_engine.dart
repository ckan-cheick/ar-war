import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/streak.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';

enum GameMode {
  /// Un seul téléphone : vagues de drones autour du joueur.
  survival,

  /// Un seul téléphone : on vise de vraies personnes, qui ont une barre de vie virtuelle.
  training,

  /// Plusieurs téléphones sur le même Wi-Fi : on se tire vraiment dessus.
  duel,
}

enum GameEventType { impact, shell,
  shot, dry, magOut, magIn, slide, bolt, hit, headshot, kill, hurt, died, respawned, droneCharge, droneShot, droneDown,
  explosion, pin, pickup, waveStart, waveClear, nearMiss, outgoingHit, notice, weaponSwap, ended,
  flashBang, smokeOut, outgoingFlash, outgoingSmoke, blinded, streakIn, jet,
}

/// Fait marquant d'une image du jeu : sert aux sons, aux vibrations et au réseau.
class GameEvent {
  const GameEvent(this.type, {this.amount = 0, this.zone, this.weapon, this.text, this.killer, this.pan = 0, this.signature});
  final GameEventType type;
  final double amount;
  final HitZone? zone;
  final WeaponId? weapon;
  final String? text;
  final String? killer;
  final double pan; // -1 gauche … 1 droite
  final List<double>? signature;
}

enum EffectKind { hole, scorch, spark, smoke, dust, chip, explosion, tracer, debris, flare }

/// Effet ancré dans le monde.
class Effect {
  Effect(this.kind, this.pos, {required this.life, this.size = .2, this.seed = 0, this.to, this.vel = V3.zero, this.floor = false, this.hostile = false, this.tint}) : facing = _horizontal(pos);
  final EffectKind kind;
  V3 pos;
  final V3? to;
  V3 vel;
  final double life, size;
  final int seed;
  final bool floor, hostile;

  /// Couleur du support touché (ARGB), relevée dans l'image de la caméra. Null sans caméra.
  final int? tint;

  /// Rattaché à un vrai mur suivi par la caméra : il ne se décale plus quand on marche.
  bool anchored = false;

  /// Direction horizontale dans laquelle s'enfonce l'impact : face au tir au début, puis inclinaison mesurée du mur.
  V3 facing;
  double age = 0;
  double get t => (age / life).clamp(0.0, 1.0);

  /// Durée des marques sur le décor, en secondes : courte, pour qu'elles partent avant de se décaler du vrai mur.
  static const holeLife = 2.0, scorchLife = 3.0;

  static V3 _horizontal(V3 p) {
    final h = V3(p.x, p.y, 0);
    return h.length < 1e-3 ? const V3(0, 1, 0) : h.normalized;
  }
}

/// Douille éjectée, en coordonnées d'écran (elle vole tout près des yeux).
class Shell {
  Shell(this.pos, this.vel, this.angle, this.spin, this.length, {this.hull = false});

  /// Cartouche de chasse : corps rouge, culot en laiton.
  final bool hull;
  Offset pos, vel;
  double angle, age = 0;
  final double spin, length;
}

enum PickupKind {
  ammo('MUNITIONS'),
  medkit('SOINS'),
  armor('GILET'),
  grenade('GRENADES'),
  piercing('BALLES PERFORANTES');

  const PickupKind(this.label);
  final String label;
}

/// Ravitaillement qui flotte devant le joueur. On le prend en le gardant un instant dans le viseur.
class Pickup {
  Pickup(this.kind, this.pos);
  final PickupKind kind;
  final V3 pos;
  double age = 0, focus = 0; // focus : 0 → 1 quand le viseur reste dessus

  /// Place à l'écran, adoucie : l'objet suit le décor sans reprendre les petits tremblements de la mesure.
  Offset? shown;

  /// Il s'en va au bout d'un moment, sauf les munitions.
  static const life = 30.0;
  double get left => kind == PickupKind.ammo ? life : life - age;
}

/// Tir qui n'a touché personne sur le moment, à revoir avec l'image prise à cet instant.
class _LateShot {
  const _LateShot(this.rig, this.aims, this.time, this.spec, this.power, this.holes);
  final CameraRig rig;
  final List<Offset> aims;
  final double time, power;
  final WeaponSpec spec;
  final List<Effect> holes;
}

enum GrenadeKind {
  frag('EXPLOSIVE', 2, 4, 1.7),
  flash('AVEUGLANTE', 1, 2, 1.35),
  smoke('FUMIGÈNE', 1, 2, 1.25);

  const GrenadeKind(this.label, this.start, this.max, this.fuse);
  final String label;
  final int start, max;
  final double fuse; // secondes avant l'effet
}

/// Nuage de fumée posé dans la pièce : il cache la personne derrière lui.
class SmokeCloud {
  SmokeCloud(this.pos, this.seed);
  final V3 pos;
  final int seed;
  double age = 0;
  static const life = 10.0, radius = 1.45;

  /// Densité : il se déploie en une seconde et se dissipe sur les trois dernières.
  double get density => math.min((age / 1.0).clamp(0.0, 1.0), ((life - age) / 3).clamp(0.0, 1.0));
}

class Grenade {
  Grenade(this.pos, this.vel, [this.kind = GrenadeKind.frag]) : fuse = kind.fuse;
  final GrenadeKind kind;
  V3 pos, vel;
  double fuse, spin = 0;
  bool grounded = false;
}

class AmmoState {
  AmmoState(this.id)
      : mag = id.spec.magazine,
        spare = id.spec.spareMags;
  final WeaponId id;
  int mag, spare;
}

class Floater {
  Floater(this.value, {required this.critical});
  double value;
  bool critical;
  double age = 0;
}

/// Tout le jeu, sans aucune dépendance à l'écran, à la caméra ni au réseau : donc entièrement testable.
class GameEngine {
  GameEngine({required this.mode, required WeaponId primary, this.duration = 0, int? seed, this.aimAssist = .012})
      : rng = math.Random(seed),
        weapons = [AmmoState(primary), if (primary != WeaponId.pistol) AmmoState(WeaponId.pistol)];

  static const maxHp = 500.0, regenDelay = 4.5, regenPerSecond = 24.0, respawnTime = 5.0, maxArmor = 200.0, piercingBonus = 1.5, targetHp = 500.0, eyeHeight = 1.5, wallDistance = 4.2;

  final GameMode mode;
  final double duration; // 0 = sans limite
  final double aimAssist;
  final math.Random rng;

  // ── Joueur
  double hp = maxHp;

  /// Gilet pare-balles : encaisse 60 % des dégâts tant qu'il tient.
  double armor = 0;

  /// Balles perforantes restantes : moitié plus de dégâts.
  int piercing = 0;
  double sinceHurt = 99, hurtFlash = 0, hurtFrom = 0;
  double? respawnIn;
  bool get alive => respawnIn == null;
  int kills = 0, deaths = 0, headshots = 0, shots = 0, hits = 0, streak = 0, bestStreak = 0, score = 0;
  double damageDealt = 0, time = 0;
  bool over = false, paused = false;

  // ── Armes
  final List<AmmoState> weapons;
  int current = 0;

  /// Grenades restantes de chaque sorte, et celle qui sera lancée.
  final stock = {for (final k in GrenadeKind.values) k: k.start};
  GrenadeKind grenade = GrenadeKind.frag;
  int get grenades => stock[GrenadeKind.frag]!;
  set grenades(int n) => stock[GrenadeKind.frag] = n;
  int get grenadesLeft => stock.values.fold(0, (a, b) => a + b);
  AmmoState get ammo => weapons[current];
  WeaponSpec get spec => ammo.id.spec;
  bool trigger = false, aiming = false;
  bool _needsRelease = false;
  double aim = 0; // 0 = hanche, 1 = visée
  double cooldown = 0, sinceShot = 9, bolt = 0;
  double? reload; // progression 0 → 1
  double swap = 0; // 1 → 0 : arme qui remonte
  int? _swapTo;
  Offset recoil = Offset.zero, _recoilVel = Offset.zero;
  Offset sway = Offset.zero;
  double moving = 0; // agitation du téléphone : 0 immobile, 1 en course
  double bob = 0;

  // ── Coups spéciaux reçus
  /// Secondes restantes : écran blanc après une grenade aveuglante, écran brouillé.
  double blind = 0, jammed = 0;

  /// Dernier adversaire qui nous a blessés, et si c'était par une récompense de série.
  String? lastBy;
  bool lastByStreak = false;
  final _incoming = <(StreakKind, String, String)>[];
  (String, String)? _striker;
  double _strikeAge = 0;
  int _bombs = 0;
  bool get underStrike => _striker != null;

  /// À l'abri d'une frappe : le téléphone pointe vers le sol. On se protège sans courir.
  bool get sheltered => rig.pitch < -.75;
  final clouds = <SmokeCloud>[];

  // ── Monde
  CameraRig rig = CameraRig.level;
  BodyTarget? _body, _before, _seen;

  /// Déplacement de la personne (azimut et hauteur, radians par seconde) : lissé, et brut entre les deux dernières images.
  Offset _drift = Offset.zero, _step = Offset.zero;

  /// Tirs manqués qui attendent l'image prise au même moment.
  final _late = <_LateShot>[];

  /// Touches retrouvées après coup (journal).
  int lateHits = 0;

  /// La caméra s'affiche un peu après la prise de vue : le joueur vise ce qu'il voit.
  static const displayDelay = .03;

  /// Dernière personne vue. [BodyTarget.time] est l'heure de la PRISE DE VUE : le résultat arrive 0,1 à 0,2 s plus tard.
  BodyTarget? get body => _body;
  set body(BodyTarget? b) {
    final a = _body;
    _body = b;
    final from = a?.heading, to = b?.heading;
    if (b == null || a == null || from == null || to == null) {
      _before = null;
      _drift = _step = Offset.zero;
    } else if (b.time - a.time > .02) {
      final dt = b.time - a.time;
      var yaw = math.atan2(to.x, to.y) - math.atan2(from.x, from.y);
      if (yaw.abs() > math.pi) yaw -= 2 * math.pi * yaw.sign;
      final move = Offset(yaw, math.asin(to.z.clamp(-1.0, 1.0)) - math.asin(from.z.clamp(-1.0, 1.0)));
      // Un saut trop grand : ce n'est plus la même personne.
      final same = move.distance < .15 + 1.6 * dt;
      _before = same ? a : null;
      _step = same ? move / dt : Offset.zero;
      _drift = same ? Offset.lerp(_drift, _step, .65)! : Offset.zero;
    }
    if (b == null) return;
    _seen = b;
    // Cette image montre où était vraiment la personne au moment de ces tirs.
    for (final s in List.of(_late.where((s) => s.time <= b.time))) {
      _late.remove(s);
      final hits = _bodyHits(bodyAt(s.time), s.rig, s.aims);
      if (hits.isEmpty) continue;
      final kept = s.holes.length - hits.length;
      s.holes.skip(math.max(0, kept)).forEach(effects.remove);
      lateHits++;
      _hitBody(hits, s.spec, s.power, s.rig.ray(s.aims.first), null);
    }
  }

  /// La personne telle qu'elle était, ou sera, à l'instant [t].
  BodyTarget? bodyAt(double t) {
    final b = _body;
    if (b == null) return null;
    final dt = t - b.time;
    if (dt >= 0) {
      final k = math.min(dt, .28);
      return _drift == Offset.zero ? b : b.shifted(_drift.dx * k, _drift.dy * k);
    }
    final a = _before;
    if (a == null) return b;
    final k = math.max(dt, a.time - b.time);
    return b.shifted(_step.dx * k, _step.dy * k);
  }

  double _bodyTolerance(CameraRig r) => aimAssist * 1.5 / math.max(1, r.focal / 1.6);
  double bodyHp = targetHp, _bodyDown = 0;
  bool locked = false;
  final drones = <Drone>[];
  final effects = <Effect>[];
  final pickups = <Pickup>[];
  final thrown = <Grenade>[];
  final shells = <Shell>[];
  double _shellIn = 0;

  /// Secousse de l'image, de 0 à 1 : tir et explosions.
  double shake = 0;
  Offset _shakeDir = Offset.zero;
  Offset get shakeOffset => _shakeDir * (shake * shake * .007);
  double get shakeZoom => 1 + shake * shake * .016;

  /// Couleur du décor réel sous un point de l'écran.
  int? Function(Offset screen)? surfaceColor;
  int wave = 0;

  /// Téléphone chaud ou à la peine : moitié moins de poussière et d'éclats.
  bool light = false;
  double _waveIn = 3, _pickupIn = 2, _supplyIn = 20;
  final _spawnQueue = <DroneKind>[];
  double _spawnIn = 0;
  int _nextId = 1;
  V3 _anchor = const V3(0, 1, 0);

  // ── Interface
  Floater? floater;
  double hitMark = 0;
  bool hitMarkKill = false;
  String? notice;
  double noticeLeft = 0;
  final _events = <GameEvent>[];

  double get timeLeft => duration <= 0 ? 0 : math.max(0, duration - time);
  double get accuracy => shots == 0 ? 0 : math.min(1, hits / shots);
  double get bodyRatio => bodyHp / targetHp;

  /// La lunette remplace l'arme à l'écran.
  bool get scoped => spec.scoped && aim > .92 && reload == null && swap == 0;

  /// Dispersion actuelle, en hauteurs d'écran.
  double get spread => spec.hipSpread + (spec.aimSpread - spec.hipSpread) * aim + moving * .012 * (1 - aim * .6);

  List<GameEvent> drain() {
    final e = List.of(_events);
    _events.clear();
    return e;
  }

  void _emit(GameEventType t, {double amount = 0, HitZone? zone, String? text, String? killer, double pan = 0, List<double>? signature}) =>
      _events.add(GameEvent(t, amount: amount, zone: zone, weapon: ammo.id, text: text, killer: killer, pan: pan, signature: signature));

  void say(String text, [double seconds = 2.4]) {
    if (notice == text && noticeLeft > .4) {
      noticeLeft = seconds;
      return;
    }
    notice = text;
    noticeLeft = seconds;
    _emit(GameEventType.notice, text: text);
  }

  // ── Commandes ────────────────────────────────────────────────────────────

  void setTrigger(bool down) {
    trigger = down;
    if (!down) _needsRelease = false;
  }

  void toggleAim() {
    if (alive && reload == null) aiming = !aiming;
  }

  void startReload() {
    if (!alive || reload != null || swap > 0 || ammo.mag >= spec.magazine) return;
    if (ammo.spare <= 0) {
      say(mode == GameMode.survival ? 'RAMASSE LES MUNITIONS' : 'PLUS DE CHARGEUR');
      return;
    }
    reload = 0;
    aiming = false;
    _emit(GameEventType.magOut);
  }

  void nextWeapon() {
    if (!alive || weapons.length < 2 || swap > 0) return;
    reload = null;
    aiming = false;
    _swapTo = (current + 1) % weapons.length;
    swap = 1;
    _emit(GameEventType.weaponSwap);
  }

  void throwGrenade() {
    if (stock[grenade] == 0) nextGrenade();
    if (!alive || stock[grenade]! <= 0) return;
    stock[grenade] = stock[grenade]! - 1;
    aiming = false;
    thrown.add(Grenade(rig.forward * .5 + rig.right * -.18 + rig.up * -.12, rig.forward * 7.5 + V3.up * 2.6, grenade));
    _emit(GameEventType.pin);
  }

  /// Passe à la sorte suivante dont il reste au moins une grenade.
  void nextGrenade() {
    const all = GrenadeKind.values;
    for (var i = 1; i < all.length; i++) {
      final k = all[(grenade.index + i) % all.length];
      if (stock[k]! <= 0) continue;
      grenade = k;
      return;
    }
  }

  // ── Boucle ───────────────────────────────────────────────────────────────

  void updateCamera(CameraRig next, double dt) {
    if (dt > 0) {
      // L'arme traîne légèrement derrière le mouvement du téléphone, comme un vrai poids.
      final dx = next.forward.dot(rig.right), dy = next.forward.dot(rig.up);
      final target = Offset((-dx / dt * .020).clamp(-.07, .07), (dy / dt * .020).clamp(-.05, .05));
      sway = Offset.lerp(sway, target, math.min(1, dt * 9))!;
    }
    rig = next;
  }

  void tick(double dt) {
    if (paused || over) return;
    dt = math.min(dt, .05);
    if (time == 0) _anchor = V3(rig.forward.x, rig.forward.y, 0).normalized;
    time += dt;
    _tickPlayer(dt);
    _tickWeapon(dt);
    _tickBody(dt);
    if (mode == GameMode.survival) _tickWaves(dt);
    _tickStreaks(dt);
    _tickDrones(dt);
    if (mode == GameMode.survival) _endWave();
    _tickPickups(dt);
    _tickWorld(dt);
    noticeLeft = math.max(0, noticeLeft - dt);
    if (noticeLeft == 0) notice = null;
    if (floater != null && (floater!.age += dt) > 1.3) floater = null;
    hitMark = math.max(0, hitMark - dt * 5);
    if (duration > 0 && time >= duration) finish();
  }

  void finish() {
    if (over) return;
    over = true;
    trigger = false;
    _emit(GameEventType.ended);
  }

  void _tickPlayer(double dt) {
    hurtFlash = math.max(0, hurtFlash - dt * .8);
    sinceHurt += dt;
    if (respawnIn != null) {
      respawnIn = respawnIn! - dt;
      if (respawnIn! <= 0) {
        respawnIn = null;
        hp = maxHp;
        sinceHurt = 99;
        hurtFlash = 0;
        for (final w in weapons) {
          w.mag = w.id.spec.magazine;
          w.spare = math.max(w.spare, 2);
        }
        for (final k in GrenadeKind.values) {
          stock[k] = math.max(stock[k]!, 1);
        }
        lastBy = null;
        lastByStreak = false;
        _emit(GameEventType.respawned);
      }
    } else if (hp < maxHp && sinceHurt > regenDelay) {
      hp = math.min(maxHp, hp + regenPerSecond * dt);
    }
  }

  void _tickWeapon(double dt) {
    // Le retard d'une image est rendu au tir suivant : la cadence ne dépend pas de la fluidité.
    cooldown = math.max(-dt, cooldown - dt);
    sinceShot += dt;
    bob += dt * (1.6 + moving * 7);
    // Ressort amorti : le recul remonte vite et retombe en douceur.
    _recoilVel = _recoilVel + recoil * (-150 * dt);
    _recoilVel = _recoilVel * math.max(0, 1 - 17 * dt);
    recoil = recoil + _recoilVel * dt;

    if (swap > 0) {
      final before = swap;
      swap = math.max(0, swap - dt / .5);
      if (before > .5 && swap <= .5 && _swapTo != null) {
        current = _swapTo!;
        _swapTo = null;
        bolt = 0;
        cooldown = 0;
        sinceShot = 9;
      }
    }
    if (bolt > 0) bolt = math.max(0, bolt - dt / spec.boltTime);

    final r = reload;
    if (r != null) {
      final n = r + dt / spec.reloadTime;
      if (r < .58 && n >= .58) _emit(GameEventType.magIn);
      if (r < .72 && n >= .72) _emit(spec.boltTime > 0 ? GameEventType.bolt : GameEventType.slide);
      if (n >= 1) {
        reload = null;
        ammo.spare--;
        ammo.mag = spec.magazine;
      } else {
        reload = n;
      }
    }

    final wantAim = aiming && alive && reload == null && swap == 0;
    aim = (aim + (wantAim ? dt : -dt) / spec.aimTime).clamp(0.0, 1.0);

    if (trigger && alive && !_needsRelease && reload == null && swap == 0 && cooldown <= 0) _fire();
  }

  void _fire() {
    if (!spec.automatic) _needsRelease = true;
    if (ammo.mag <= 0) {
      _needsRelease = true;
      _emit(GameEventType.dry);
      startReload();
      return;
    }
    ammo.mag--;
    shots++;
    cooldown += spec.interval;
    sinceShot = 0;
    if (spec.boltTime > 0) {
      bolt = 1;
      _emit(GameEventType.bolt);
    }
    _emit(GameEventType.shot);
    _power = piercing > 0 ? piercingBonus : 1;
    if (piercing > 0 && --piercing == 0) say('FIN DES BALLES PERFORANTES', 1.6);
    final a = rng.nextDouble() * math.pi * 2, r = math.sqrt(rng.nextDouble()) * spread;
    final aimPoint = recoil + Offset(math.cos(a) * r, math.sin(a) * r);
    final kick = spec.recoil * (1 - aim * .35);
    _recoilVel += Offset((rng.nextDouble() - .5) * kick * 14, -kick * 26);
    _shake(spec.shake);
    if (spec.boltTime > 0) {
      _shellIn = spec.boltTime * .525; // la douille sort quand on tire la culasse
    } else {
      _eject();
    }
    // Les plombs s'écartent avec la distance : le zoom agrandit donc aussi la gerbe à l'écran.
    final cone = spec.pelletSpread * rig.focal / 1.6;
    _resolveShot([
      for (var i = 0; i < spec.pellets; i++)
        i == 0 ? aimPoint : aimPoint + Offset.fromDirection(rng.nextDouble() * 2 * math.pi, math.sqrt(rng.nextDouble()) * cone),
    ]);
    if (ammo.mag == 0 && ammo.spare == 0) say(mode == GameMode.survival ? 'RAMASSE LES MUNITIONS' : 'PLUS DE CHARGEUR');
  }

  double _power = 1;

  /// Un tir : une balle, ou plusieurs plombs qui comptent ensemble pour une seule touche.
  void _resolveShot(List<Offset> aims) {
    // 1. Drones : le plus proche dans la ligne de mire de chaque plomb.
    final struck = <Drone, (double, bool)>{};
    final rest = <Offset>[];
    for (final aim in aims) {
      Drone? best;
      for (final d in drones.where((d) => d.alive)) {
        if (_droneHit(d, aim) && (best == null || d.distance < best.distance)) best = d;
      }
      if (best == null) {
        rest.add(aim);
        continue;
      }
      final centre = rig.project(best.pos);
      final size = Drone.imageHeight * best.kind.scale / best.distance * rig.focal;
      final weak = centre != null && (centre.pos - aim).distance < size * .13 + aimAssist * .3;
      final (dmg, was) = struck[best] ?? (0.0, false);
      struck[best] = (dmg + spec.damageAt(best.distance) * _power * (weak ? 2 : 1), was || weak && aims.length == 1);
    }
    for (final MapEntry(key: d, value: (dmg, weak)) in struck.entries) {
      _damageDrone(d, dmg, weak);
      _sparks(rig.ray(aims.first) * d.distance, 7);
    }
    if (rest.isEmpty) return;
    // 2. Vraies personnes.
    final people = mode != GameMode.survival && _bodyDown <= 0;
    if (people) {
      final hits = _bodyHits(bodyAt(time - displayDelay), rig, rest);
      if (hits.isNotEmpty) {
        _hitBody(hits, spec, _power, rig.ray(rest.first), surfaceColor?.call(rest.first));
        return;
      }
    }
    // 3. Décor : trou de balle, jet de poussière et éclats de la couleur du support.
    final holes = <Effect>[];
    for (final (i, aim) in rest.indexed) {
      final (point, floor) = surface(rig.ray(aim));
      final tint = surfaceColor?.call(aim);
      if (effects.where((e) => e.kind == EffectKind.hole).length >= 40) effects.remove(effects.firstWhere((e) => e.kind == EffectKind.hole));
      final hole = Effect(EffectKind.hole, point, life: Effect.holeLife, size: .19 * spec.hole * (.85 + rng.nextDouble() * .3), seed: rng.nextInt(1000), floor: floor, tint: tint);
      effects.add(hole);
      holes.add(hole);
      final dir = rig.ray(aim), normal = floor ? V3.up : -V3(dir.x, dir.y, 0).normalized;
      // Une gerbe de plombs ne lève pas huit nuages : le téléphone doit rester fluide.
      final many = rest.length > 1;
      if (!many || i.isEven) _dust(point, normal, tint, many ? 1 : 4, .30 * spec.hole);
      _chips(point, normal, tint, many ? 2 : (6 * spec.hole).round());
      if (rng.nextDouble() < .35) _sparks(point, many ? 1 : 2);
      if (i == 0) _emit(GameEventType.impact, amount: point.length, pan: _pan(point));
    }
    if (people) _late.add(_LateShot(rig, rest, time - displayDelay, spec, _power, holes));
  }

  List<BodyHit> _bodyHits(BodyTarget? b, CameraRig r, List<Offset> aims) {
    if (b == null || _bodyDown > 0) return const [];
    return [
      for (final a in aims)
        if (b.hitTest(r, a, tolerance: _bodyTolerance(r)) case final hit?) hit,
    ];
  }

  void _hitBody(List<BodyHit> hits, WeaponSpec weapon, double power, V3 dir, int? tint) {
    final dmg = hits.fold(0.0, (s, h) => s + weapon.damageAt(h.distance) * power * h.zone.multiplier).roundToDouble();
    final head = hits.where((h) => h.zone == HitZone.head).length * 2 > hits.length, zone = head ? HitZone.head : hits.first.zone == HitZone.head ? HitZone.torso : hits.first.zone;
    _registerHit(dmg, head);
    _dust(dir * hits.first.distance, -dir, tint, 2, .22);
    if (mode == GameMode.duel) {
      _emit(GameEventType.outgoingHit, amount: dmg, zone: zone, signature: _body!.signature);
      return;
    }
    bodyHp = math.max(0, bodyHp - dmg);
    if (bodyHp <= 0) {
      _bodyDown = 3;
      _registerKill(head, 'CIBLE ÉLIMINÉE');
    }
  }

  /// Poussière projetée vers le tireur, vite freinée par l'air puis qui flotte.
  void _dust(V3 at, V3 normal, int? tint, int n, double size) {
    for (var i = 0; i < (light ? (n + 1) ~/ 2 : n); i++) {
      final side = V3(rng.nextDouble() - .5, rng.nextDouble() - .5, rng.nextDouble() - .4);
      // La première bouffée est dense et rapide, les suivantes traînent.
      final v = normal * (i == 0 ? 2.6 : .5 + rng.nextDouble() * 1.4) + side * 1.3;
      effects.add(Effect(EffectKind.dust, at + normal * .02, life: i == 0 ? .45 : .8 + rng.nextDouble() * .9, size: size * (.7 + rng.nextDouble() * .7), seed: rng.nextInt(1000), vel: v, tint: tint));
    }
  }

  /// Éclats qui sautent, retombent et rebondissent au sol.
  void _chips(V3 at, V3 normal, int? tint, int n) {
    for (var i = 0; i < (light ? n ~/ 2 : n); i++) {
      final v = normal * (.8 + rng.nextDouble() * 2.4) + V3(rng.nextDouble() - .5, rng.nextDouble() - .5, rng.nextDouble() * .9 - .2) * 3.2;
      final big = rng.nextDouble();
      effects.add(Effect(EffectKind.chip, at + normal * .02, life: 1.1 + rng.nextDouble() * .9, size: .005 + big * big * .020, seed: rng.nextInt(1000), vel: v, tint: tint));
    }
  }

  void _shake(double power) {
    shake = math.max(shake, power);
    final a = rng.nextDouble() * math.pi * 2;
    _shakeDir = Offset(math.cos(a), math.sin(a));
  }

  void _eject() {
    if (shells.length > 12) shells.removeAt(0);
    shells.add(Shell(Offset.zero, Offset(.75 + rng.nextDouble() * .45, -.85 - rng.nextDouble() * .4), rng.nextDouble() * 6, 14 + rng.nextDouble() * 16, spec.shell, hull: spec.pellets > 1));
    _emit(GameEventType.shell);
  }

  /// Point touché dans le décor supposé : le sol à hauteur d'yeux, sinon un mur à distance moyenne.
  (V3, bool) surface(V3 dir) {
    if (dir.z < -.12) {
      final t = eyeHeight / -dir.z;
      if (t < wallDistance * 1.25) return (dir * t, true);
    }
    return (dir * wallDistance, false);
  }

  bool _droneHit(Drone d, Offset at) {
    final p = rig.project(d.pos);
    if (p == null) return false;
    final h = Drone.imageHeight * d.kind.scale / p.depth * rig.focal;
    final o = at - p.pos, a = h * .50 + aimAssist, b = h * .21 + aimAssist;
    return (o.dx * o.dx) / (a * a) + (o.dy * o.dy) / (b * b) <= 1;
  }

  void _sparks(V3 at, int n) {
    for (var i = 0; i < n; i++) {
      final v = V3(rng.nextDouble() - .5, rng.nextDouble() - .5, rng.nextDouble() * .9) * (2.4 + rng.nextDouble() * 2);
      effects.add(Effect(EffectKind.spark, at, life: .18 + rng.nextDouble() * .22, size: .012, vel: v - at.normalized * 1.2));
    }
  }

  void _registerHit(double dmg, bool critical) {
    hits++;
    damageDealt += dmg;
    score += dmg.round();
    if (critical) headshots++;
    if (floater == null) {
      floater = Floater(dmg, critical: critical);
    } else {
      floater!
        ..value += dmg
        ..critical = critical
        ..age = 0;
    }
    hitMark = 1;
    hitMarkKill = false;
    _emit(critical ? GameEventType.headshot : GameEventType.hit, amount: dmg);
  }

  void _registerKill(bool critical, String text, {bool counts = true}) {
    kills++;
    if (counts) streak++;
    bestStreak = math.max(bestStreak, streak);
    score += critical ? 150 : 100;
    hitMarkKill = true;
    hitMark = 1.4;
    _emit(GameEventType.kill, zone: critical ? HitZone.head : null);
    say(mode != GameMode.duel && streak > 1 && streak % 5 == 0 ? 'SÉRIE DE $streak' : critical ? '${mode == GameMode.survival ? 'TIR CRITIQUE' : 'TIR À LA TÊTE'}  ·  $text' : text);
  }

  /// Réseau : notre tir a bien éliminé quelqu'un.
  /// Une élimination due à une récompense compte au score, mais ne prolonge pas la série.
  void confirmKill(String victim, {bool headshot = false, bool byStreak = false}) => _registerKill(headshot, '${victim.toUpperCase()} ÉLIMINÉ', counts: !byStreak);

  void _damageDrone(Drone d, double dmg, bool critical, {bool blast = false}) {
    dmg = dmg.roundToDouble();
    d.hp -= dmg;
    d.hitFlash = 1;
    if (blast) {
      damageDealt += dmg;
      score += dmg.round();
      hitMark = 1;
    } else {
      _registerHit(dmg, critical);
    }
    if (d.hp <= 0) {
      d.destroy();
      effects.add(Effect(EffectKind.explosion, d.pos, life: .9, size: 1.5 * d.kind.scale, seed: rng.nextInt(1000)));
      _emit(GameEventType.droneDown, pan: _pan(d.pos));
      if (d.owner == null) {
        _registerKill(critical, '${d.kind.label.toUpperCase()} DÉTRUIT');
      } else {
        // Le drone d'un adversaire n'est pas un joueur : il ne compte ni au score du duel, ni dans la série.
        hitMarkKill = true;
        hitMark = 1.4;
        _emit(GameEventType.kill);
        say('DRONE DE ${d.ownerName!.toUpperCase()} ABATTU');
      }
      score += d.kind.xp;
      // Un drone abattu lâche parfois son chargement.
      if (rng.nextDouble() < .25) dropPickup(_needed());
    }
  }

  double _pan(V3 p) => p.normalized.dot(rig.right).clamp(-1.0, 1.0);

  // ── Dégâts reçus ─────────────────────────────────────────────────────────

  /// [from] : direction de l'attaque dans le monde (pour l'indicateur), si elle est connue.
  /// [by] : identifiant de l'adversaire responsable ; [byStreak] : par son drone ou sa frappe aérienne.
  void hurt(double amount, {V3? from, String? killer, String? by, bool byStreak = false}) {
    if (!alive || over || amount <= 0) return;
    if (by != null) {
      lastBy = by;
      lastByStreak = byStreak;
    }
    final soaked = math.min(armor, amount * .6);
    armor -= soaked;
    hp = math.max(0, hp - amount + soaked);
    sinceHurt = 0;
    hurtFlash = math.min(1, hurtFlash + .35 + amount / 220);
    hurtFrom = from == null ? 0 : math.atan2(from.dot(rig.right), from.dot(rig.forward));
    _recoilVel += Offset((rng.nextDouble() - .5) * .5, (rng.nextDouble() - .5) * .4);
    _emit(GameEventType.hurt, amount: amount, pan: from == null ? 0 : _pan(from));
    if (hp <= 0) {
      deaths++;
      streak = 0;
      trigger = false;
      aiming = false;
      reload = null;
      armor = 0;
      piercing = 0;
      blind = jammed = 0;
      _striker = null;
      for (final d in drones.where((d) => d.owner != null)) {
        d.leaving = true;
      }
      _emit(GameEventType.died, killer: killer);
      if (mode == GameMode.survival) {
        finish();
      } else {
        respawnIn = respawnTime;
      }
    }
  }

  // ── Cible réelle ─────────────────────────────────────────────────────────

  void _tickBody(double dt) {
    if (_bodyDown > 0) {
      _bodyDown -= dt;
      if (_bodyDown <= 0) bodyHp = targetHp;
    }
    if (_body != null && time - _body!.time > .7) body = null;
    _late.removeWhere((s) => time - s.time > .5);
    // Derrière la fumée, le viseur ne trahit plus personne. Les balles, elles, passent.
    locked = !veiled(rig.ray(recoil)) && bodyAt(time - displayDelay)?.hitTest(rig, recoil, tolerance: aimAssist) != null || drones.any((d) => d.alive && _droneHit(d, recoil));
  }

  // ── Vagues de drones ─────────────────────────────────────────────────────

  static List<DroneKind> composition(int wave) => [
        for (var i = 0; i < 2 + wave; i++) i % 3 == 2 && wave > 1 || wave == 1 && i == 2 ? DroneKind.scout : DroneKind.striker,
        for (var i = 0; i < wave ~/ 3; i++) DroneKind.heavy,
      ];

  bool _waveActive = false;

  void _tickWaves(double dt) {
    if (!_waveActive) {
      _waveIn -= dt;
      if (_waveIn <= 0) {
        wave++;
        _waveActive = true;
        _spawnQueue.addAll(composition(wave)..shuffle(rng));
        _spawnIn = 0;
        say('VAGUE $wave', 2.2);
        _emit(GameEventType.waveStart, amount: wave.toDouble());
      }
    }
    if (_spawnQueue.isNotEmpty) {
      _spawnIn -= dt;
      final active = drones.where((d) => d.alive).length;
      if (_spawnIn <= 0 && active < math.min(6, 2 + wave)) {
        spawn(_spawnQueue.removeAt(0));
        _spawnIn = 1.1;
      }
    }
  }

  void _tickDrones(double dt) {
    final aggression = 1.0 + (math.max(0, wave - 1) * .08).clamp(0.0, .8);
    for (final d in List.of(drones)) {
      switch (d.tick(dt, aggression: aggression)) {
        case DroneAction.none:
          break;
        case DroneAction.charge:
          _emit(GameEventType.droneCharge, pan: _pan(d.pos));
        case DroneAction.shoot:
          _droneShoot(d);
        case DroneAction.ram:
          d.destroy();
          _blast(d.pos, 2.2, 0);
          hurt(d.kind.damage, from: d.pos);
      }
      if (d.owner != null && d.age > droneStay) d.leaving = true;
    }
    drones.removeWhere((d) => (d.dying ?? 0) > 1.3 || d.gone);
  }

  void _endWave() {
    if (_waveActive && _spawnQueue.isEmpty && !drones.any((d) => d.alive)) {
      _waveActive = false;
      _waveIn = 5;
      score += wave * 100;
      hp = math.min(maxHp, hp + 60);
      if (wave.isEven) grenades = math.min(4, grenades + 1);
      dropPickup(PickupKind.ammo);
      dropPickup(_needed());
      say('VAGUE $wave TERMINÉE', 2.6);
      _emit(GameEventType.waveClear, amount: wave.toDouble());
    }
  }

  Drone spawn(DroneKind kind, {double? yaw, double? distance}) {
    // Les premières vagues arrivent de face, ensuite de partout.
    final arc = wave <= 1 ? 1.2 : wave == 2 ? 2.6 : 2 * math.pi;
    final a = yaw ?? math.atan2(_anchor.x, _anchor.y) + (rng.nextDouble() - .5) * arc;
    final d = Drone(id: _nextId++, kind: kind, pos: direction(a, .10 + rng.nextDouble() * .16) * (distance ?? 10 + rng.nextDouble() * 4), rng: rng);
    drones.add(d);
    return d;
  }

  void _droneShoot(Drone d) {
    if (!alive) return;
    // Bouger pour de vrai réduit nettement la précision des drones.
    final chance = (.70 - moving * .45 - d.distance * .012).clamp(.10, .8) * (veiled(d.pos) ? .35 : 1);
    final hit = rng.nextDouble() < chance;
    final target = hit ? rig.forward * .3 + rig.up * -.25 : rig.right * ((rng.nextBool() ? 1 : -1) * (.5 + rng.nextDouble())) + V3(0, 0, rng.nextDouble() * .6);
    effects.add(Effect(EffectKind.tracer, d.pos + V3(0, 0, -.1), life: .10, to: target, hostile: true));
    _emit(GameEventType.droneShot, pan: _pan(d.pos), amount: d.distance);
    if (hit) {
      hurt(d.kind.damage, from: d.pos, killer: d.ownerName, by: d.owner, byStreak: true);
    } else {
      _emit(GameEventType.nearMiss, pan: _pan(target));
    }
  }

  // ── Séries d'éliminations reçues ─────────────────────────────────────────

  /// Durée de présence d'un drone adverse, avertissement avant une frappe et durée du brouillage (secondes).
  static const droneStay = 25.0, strikeWarning = 4.0, jamTime = 6.0;

  /// Dégâts d'une bombe : cinq tuent un joueur debout ; à l'abri, il n'en passe qu'un cinquième.
  static const bombDamage = 115.0, bombs = 5;

  /// Un adversaire a gagné une récompense contre nous. À terre, on la reçoit au retour en jeu.
  void receiveStreak(StreakKind kind, {required String by, required String name}) => _incoming.add((kind, by, name));

  /// Grenade aveuglante d'un adversaire, plus ou moins près (0 à 1).
  void blinded(double strength, {String? name}) {
    if (!alive || over) return;
    blind = math.max(blind, 1.1 + 2.4 * strength.clamp(0, 1));
    if (name != null) say('AVEUGLÉ PAR ${name.toUpperCase()}');
    _emit(GameEventType.blinded);
  }

  /// Fumée d'un adversaire, posée là où on le voit.
  void addCloud(V3 at) => clouds.add(SmokeCloud(at, rng.nextInt(1000)));

  /// De la fumée cache-t-elle cette direction ?
  bool veiled(V3 dir) => clouds.any((c) => c.density > .5 && dir.angleTo(c.pos) < math.atan(SmokeCloud.radius * .8 / math.max(.6, c.pos.length)));

  void _tickStreaks(double dt) {
    blind = math.max(0, blind - dt);
    jammed = math.max(0, jammed - dt);
    if (alive) {
      for (final (kind, by, name) in _incoming) {
        final who = name.toUpperCase();
        switch (kind) {
          case StreakKind.drone:
            spawn(DroneKind.striker, yaw: rig.yaw + (rng.nextBool() ? .45 : -.45), distance: 8)
              ..owner = by
              ..ownerName = name;
            say('DRONE DE $who : ABATS-LE', 3);
          case StreakKind.jam:
            jammed = jamTime;
            say('ÉCRAN BROUILLÉ PAR $who', 3);
          case StreakKind.strike:
            _striker = (by, name);
            _strikeAge = 0;
            _bombs = 0;
            say('FRAPPE AÉRIENNE : VISE LE SOL', strikeWarning);
        }
        _emit(GameEventType.streakIn, text: kind.name);
      }
      _incoming.clear();
    }
    final s = _striker;
    if (s == null) return;
    final before = _strikeAge;
    _strikeAge += dt;
    if (before < strikeWarning - 1.4 && _strikeAge >= strikeWarning - 1.4) _emit(GameEventType.jet);
    if (_strikeAge < strikeWarning + _bombs * .45) return;
    _bombs++;
    final at = direction(rig.yaw + (rng.nextDouble() - .5) * 1.5, 0) * (3.2 + rng.nextDouble() * 3), safe = sheltered;
    if (_bombs == bombs) _striker = null;
    if (_bombs == 1 && safe) say('À L\'ABRI', 1.6);
    _blast(V3(at.x, at.y, -eyeHeight), 3, 0);
    hurt(bombDamage * (safe ? .2 : 1), from: at, killer: s.$2, by: s.$1, byStreak: true);
  }

  // ── Ravitaillement ───────────────────────────────────────────────────────

  /// Ce qui aide le plus maintenant, avec une part de hasard.
  PickupKind _needed() {
    final fights = mode != GameMode.training;
    final weights = {
      PickupKind.ammo: ammo.spare < 3 ? 3 : 1,
      if (fights) PickupKind.medkit: hp < maxHp * .5 ? 6 : hp < maxHp * .85 ? 2 : 0,
      if (fights) PickupKind.armor: armor < maxArmor / 2 ? 2 : 0,
      PickupKind.grenade: grenadesLeft < 3 ? 2 : grenades < 4 ? 1 : 0,
      PickupKind.piercing: piercing == 0 ? 2 : 0,
    }..removeWhere((k, _) => pickups.any((p) => p.kind == k));
    var n = rng.nextInt(math.max(1, weights.values.fold(0, (a, b) => a + b)));
    for (final MapEntry(:key, :value) in weights.entries) {
      if ((n -= value) < 0) return key;
    }
    return PickupKind.ammo;
  }

  /// Fait apparaître un objet DEVANT le joueur, un peu au-dessus de l'arme, à côté du viseur et des objets déjà là.
  void dropPickup(PickupKind kind) {
    if (pickups.any((p) => p.kind == kind)) return;
    final side = rng.nextBool() ? 1 : -1, pitch = rig.pitch.clamp(-.35, .35) + .06;
    for (final off in [.25, -.25, .42, -.42, .60, -.60]) {
      final at = direction(rig.yaw + off * side, pitch) * 2.4;
      if (pickups.any((p) => p.pos.angleTo(at) < .13)) continue;
      pickups.add(Pickup(kind, at));
      return;
    }
  }

  void _tickPickups(double dt) {
    final low = weapons.every((w) => w.spare == 0) || ammo.spare == 0 && ammo.mag <= spec.magazine ~/ 3;
    _pickupIn -= dt;
    if (low && _pickupIn <= 0) {
      dropPickup(PickupKind.ammo);
      say('RAMASSE LES MUNITIONS', 3);
      _pickupIn = 6;
    }
    // Sans vague à terminer, le ravitaillement arrive à intervalles réguliers.
    _supplyIn -= dt;
    if (_supplyIn <= 0 && alive) {
      _supplyIn = mode == GameMode.survival ? 35 : 25;
      if (mode != GameMode.survival || hp < maxHp * .5) dropPickup(mode == GameMode.survival ? PickupKind.medkit : _needed());
    }
    for (final p in List.of(pickups)) {
      p.age += dt;
      final s = rig.project(p.pos), was = p.shown;
      // Un petit écart est rattrapé doucement, un grand tout de suite.
      p.shown = s == null || was == null ? s?.pos : Offset.lerp(was, s.pos, 1 - math.exp(-dt * (6 + 2500 * (s.pos - was).distance)));
      final near = s != null && s.pos.distance < .20;
      p.focus = (p.focus + (near && alive ? dt / .55 : -dt * 2)).clamp(0.0, 1.0);
      if (p.focus >= 1) {
        pickups.remove(p);
        _take(p.kind);
      } else if (p.left <= 0) {
        pickups.remove(p);
      }
    }
  }

  void _take(PickupKind kind) {
    switch (kind) {
      case PickupKind.ammo:
        for (final w in weapons) {
          w.spare = math.min(6, w.spare + 2);
        }
        say('+2 CHARGEURS');
      case PickupKind.medkit:
        hp = math.min(maxHp, hp + 250);
        say('+250 SANTÉ');
      case PickupKind.armor:
        armor = maxArmor;
        say('GILET PARE-BALLES');
      case PickupKind.grenade:
        for (final k in GrenadeKind.values) {
          stock[k] = math.min(k.max, stock[k]! + (k == GrenadeKind.frag ? 2 : 1));
        }
        say('GRENADES : +2 ET +1 DE CHAQUE');
      case PickupKind.piercing:
        piercing = spec.magazine * 2;
        say('$piercing BALLES PERFORANTES');
    }
    _emit(GameEventType.pickup);
  }

  // ── Projectiles et effets ────────────────────────────────────────────────

  void _tickWorld(double dt) {
    for (final g in List.of(thrown)) {
      g.fuse -= dt;
      g.spin += dt * (g.grounded ? 2 : 9);
      g.vel = g.vel + V3(0, 0, -9.8 * dt);
      g.pos = g.pos + g.vel * dt;
      if (g.pos.z < -eyeHeight) {
        g.pos = V3(g.pos.x, g.pos.y, -eyeHeight);
        g.vel = V3(g.vel.x * .45, g.vel.y * .45, -g.vel.z * .35);
        g.grounded = true;
      }
      if (g.fuse <= 0 || g.kind != GrenadeKind.smoke && _reaches(g)) {
        thrown.remove(g);
        switch (g.kind) {
          case GrenadeKind.frag:
            _blast(g.pos, grenadeRadius, 320);
          case GrenadeKind.flash:
            _flashBang(g.pos);
          case GrenadeKind.smoke:
            addCloud(V3(g.pos.x, g.pos.y, -.35));
            _emit(GameEventType.smokeOut, amount: g.pos.length, pan: _pan(g.pos));
            if (mode == GameMode.duel) _emit(GameEventType.outgoingSmoke);
        }
      }
    }
    for (final c in clouds) {
      c.age += dt;
    }
    clouds.removeWhere((c) => c.age >= SmokeCloud.life);
    for (final e in effects) {
      // Une trace que rien n'accroche au vrai mur se décale quand on marche : elle s'efface plus vite.
      e.age += dt * ((e.kind == EffectKind.hole || e.kind == EffectKind.scorch) && !e.anchored ? 1 + moving * 2 : 1);
      if (e.vel.length > 0) {
        if (e.kind == EffectKind.dust) e.vel = e.vel * math.exp(-4.5 * dt) + V3(0, 0, .12 * dt);
        if (e.kind == EffectKind.spark || e.kind == EffectKind.debris || e.kind == EffectKind.chip) e.vel = e.vel + V3(0, 0, -9 * dt);
        e.pos = e.pos + e.vel * dt;
        if (e.kind == EffectKind.chip && e.pos.z < -eyeHeight && e.vel.z < 0) {
          e.pos = V3(e.pos.x, e.pos.y, -eyeHeight);
          e.vel = e.vel.z > -.7 ? V3.zero : V3(e.vel.x * .5, e.vel.y * .5, -e.vel.z * .3);
        }
      }
    }
    for (final s in shells) {
      s.age += dt;
      s.vel += Offset(0, 4.4 * dt);
      s.pos += s.vel * dt;
      s.angle += s.spin * dt;
    }
    shells.removeWhere((s) => s.age > .9);
    if (_shellIn > 0) {
      _shellIn -= dt;
      if (_shellIn <= 0) _eject();
    }
    shake = math.max(0, shake - dt * 7);
    effects.removeWhere((e) => e.age >= e.life);
  }

  void _blast(V3 at, double radius, double damage) {
    effects.add(Effect(EffectKind.explosion, at + const V3(0, 0, .5), life: 1.15, size: radius * .95, seed: rng.nextInt(1000)));
    effects.add(Effect(EffectKind.scorch, V3(at.x, at.y, -eyeHeight), life: Effect.scorchLife, size: 1.5, floor: true, seed: rng.nextInt(1000)));
    _dust(at + const V3(0, 0, .2), V3.up, surfaceColor == null ? null : 0xFF8A8278, 6, 1.3);
    for (var i = 0; i < 14; i++) {
      final v = V3(rng.nextDouble() - .5, rng.nextDouble() - .5, rng.nextDouble()) * 9;
      effects.add(Effect(EffectKind.debris, at, life: .5 + rng.nextDouble() * .5, size: .02, vel: v));
    }
    _recoilVel += Offset((rng.nextDouble() - .5) * 1.2, -.8);
    _shake(at.length < 6 ? 1.6 : 1);
    _emit(GameEventType.explosion, pan: _pan(at), amount: at.length);
    if (damage <= 0) return;
    for (final d in List.of(drones.where((d) => d.alive))) {
      final r = (d.pos - at).length;
      if (r < radius) _damageDrone(d, damage * (1 - r / radius * .6), false, blast: true);
    }
    final who = _seen, there = _personAt();
    if (who == null || there == null) return;
    final r = V3(there.x - at.x, there.y - at.y, 0).length;
    if (r >= radius) return;
    final dmg = (personBlast * (1 - r / radius * .65)).roundToDouble();
    _registerHit(dmg, false);
    if (mode == GameMode.duel) {
      _emit(GameEventType.outgoingHit, amount: dmg, zone: HitZone.torso, signature: who.signature);
      return;
    }
    bodyHp = math.max(0, bodyHp - dmg);
    if (bodyHp <= 0) {
      _bodyDown = 3;
      _registerKill(false, 'CIBLE ÉLIMINÉE');
    }
  }

  /// Portée d'une grenade aveuglante (mètres).
  static const flashRadius = 6.0;

  void _flashBang(V3 at) {
    effects.add(Effect(EffectKind.flare, at, life: .45, size: 2.6));
    _shake(.8);
    _emit(GameEventType.flashBang, pan: _pan(at), amount: at.length);
    // Trop près et en face : on s'éblouit aussi un peu soi-même.
    if (at.length < 5 && at.normalized.dot(rig.forward) > .6) blind = math.max(blind, .7);
    for (final d in drones.where((d) => d.alive && (d.pos - at).length < flashRadius)) {
      d.stun = 4;
      hitMark = 1;
    }
    final who = _seen, there = _personAt();
    if (who == null || there == null) return;
    final r = V3(there.x - at.x, there.y - at.y, 0).length;
    if (r >= flashRadius) return;
    hitMark = 1;
    say('CIBLE AVEUGLÉE');
    if (mode == GameMode.duel) _emit(GameEventType.outgoingFlash, amount: 1 - r / flashRadius * .7, signature: who.signature);
  }

  /// Dégâts d'une grenade qui éclate sur une personne ; il en reste un tiers à [grenadeRadius].
  static const personBlast = 420.0, grenadeRadius = 4.2;

  /// Où se tient la personne vue (sol, mètres). On s'en souvient 2,5 s : on la perd souvent de vue en lançant.
  V3? _personAt() {
    final b = bodyAt(time - displayDelay) ?? _seen, h = b?.heading;
    if (mode == GameMode.survival || _bodyDown > 0 || b == null || h == null || time - b.time > 2.5) return null;
    return V3(h.x, h.y, 0).normalized * b.distance;
  }

  /// La grenade arrive-t-elle sur quelqu'un ou contre un drone ?
  bool _reaches(Grenade g) {
    if (drones.any((d) => d.alive && (d.pos - g.pos).length < .55 + .45 * d.kind.scale)) return true;
    final p = _personAt();
    if (p == null) return false;
    final way = p.normalized, along = g.pos.dot(way);
    final aside = (V3(g.pos.x, g.pos.y, 0) - way * along).length;
    return along > p.length - .5 && along < p.length + 1.5 && aside < 1.1;
  }

  // ── Image de l'arme à afficher ───────────────────────────────────────────

  String get weaponFrame {
    final r = reload;
    if (r != null) return 'rel_${(r * 18).floor().clamp(0, 17).toString().padLeft(2, '0')}';
    if (spec.boltTime > 0 && bolt > 0 && bolt < .8 && aim < .3) return 'bolt_${((1 - bolt / .8) * 4).floor().clamp(0, 3)}';
    final kick = sinceShot < .035 ? 1 : sinceShot < .075 ? 2 : sinceShot < .115 ? 3 : 0;
    if (aim >= 1 && !spec.scoped) return kick == 0 || kick == 3 ? 'ads_0' : 'ads_f$kick';
    if (aim > 0) return 'ads_t${(aim * 3).ceil().clamp(1, 3)}';
    return kick == 0 ? 'hip_0' : 'hip_f$kick';
  }
}
