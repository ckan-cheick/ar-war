import 'dart:math' as math;

import 'package:ar_war/features/game/engine/math3d.dart';

enum DroneKind {
  /// Petit drone kamikaze : fonce sur le joueur et explose.
  scout(hp: 50, scale: .95, speed: 2.6, damage: 90, xp: 40, label: 'Kamikaze'),

  /// Drone de combat : se décale et tire par rafales de 3.
  striker(hp: 125, scale: 1.15, speed: 1.5, damage: 16, xp: 70, label: 'Chasseur'),

  /// Drone lourd : lent, blindé, double canon.
  heavy(hp: 380, scale: 1.45, speed: .8, damage: 20, xp: 180, label: 'Blindé');

  const DroneKind({required this.hp, required this.scale, required this.speed, required this.damage, required this.xp, required this.label});
  final double hp, scale, speed, damage;
  final int xp;
  final String label;
}

/// Ce que le drone fait ce tour-ci (le moteur applique les conséquences).
enum DroneAction { none, charge, shoot, ram }

class Drone {
  Drone({required this.id, required this.kind, required this.pos, required math.Random rng})
      : hp = kind.hp,
        _rng = rng,
        _phase = rng.nextDouble() * 6.28 {
    _wait = 1.6 + rng.nextDouble() * 1.6;
    _newGoal();
  }

  /// Hauteur réelle couverte par l'image du drone (mètres, échelle 1).
  static const imageHeight = .687;

  final int id;
  final DroneKind kind;
  final math.Random _rng;
  final double _phase;
  V3 pos;
  V3 vel = V3.zero;
  double hp;
  double age = 0;
  double hitFlash = 0; // éclair blanc quand il est touché
  double charging = 0; // 0 → 1 : œil qui s'illumine avant le tir
  double? dying; // secondes depuis la destruction (il tombe en fumant)
  double spin = 0;

  /// Drone envoyé par un adversaire : qui, et comment il s'appelle.
  String? owner, ownerName;

  /// Il rompt le combat et s'éloigne.
  bool leaving = false;
  bool get gone => leaving && distance > 16;

  /// Ébloui par une grenade : secondes pendant lesquelles il dérive sans tirer.
  double stun = 0;

  late V3 _goal;
  double _wait = 2, _goalLeft = 0;
  int _burst = 0;

  bool get alive => dying == null;
  double get distance => pos.length;

  void _newGoal() {
    final yaw = math.atan2(pos.x, pos.y) + (_rng.nextDouble() - .5) * 1.1;
    final d = switch (kind) { DroneKind.scout => 0.0, DroneKind.striker => 4.0 + _rng.nextDouble() * 4, DroneKind.heavy => 7.0 + _rng.nextDouble() * 3 };
    final h = -.2 + _rng.nextDouble() * 1.7;
    _goal = V3(math.sin(yaw) * d, math.cos(yaw) * d, h);
    _goalLeft = 1.4 + _rng.nextDouble() * 1.8;
  }

  DroneAction tick(double dt, {double aggression = 1}) {
    age += dt;
    hitFlash = math.max(0, hitFlash - dt * 7);
    if (dying != null) {
      dying = dying! + dt;
      vel = vel + V3(0, 0, -7.5 * dt);
      pos = pos + vel * dt;
      spin += dt * 5;
      return DroneAction.none;
    }
    if (leaving) {
      charging = 0;
      vel = V3.lerp(vel, V3(pos.x, pos.y, 0).normalized * 5 + const V3(0, 0, 3), math.min(1, dt * 1.5));
      pos = pos + vel * dt;
      return DroneAction.none;
    }
    if (stun > 0) {
      stun -= dt;
      charging = 0;
      _burst = 0;
      _wait = 1.4;
      vel = vel * math.exp(-2 * dt);
      pos = pos + (vel + V3(math.sin(age * 7) * .5, math.cos(age * 6) * .5, 0)) * dt;
      return DroneAction.none;
    }
    if (kind == DroneKind.scout) {
      final side = V3(pos.y, -pos.x, 0).normalized;
      final aim = V3(0, 0, -.1) + side * (math.sin(age * 2.3 + _phase) * math.min(distance * .45, 2.2)) + V3(0, 0, math.sin(age * 3.1 + _phase) * .35);
      _steer(aim, dt, 2.2 * aggression);
      if (distance < 1.15) return DroneAction.ram;
      return DroneAction.none;
    }
    _goalLeft -= dt;
    if (_goalLeft <= 0) _newGoal();
    _steer(_goal + V3(0, 0, math.sin(age * 1.7 + _phase) * .12), dt, charging > 0 ? .35 : 1);
    _wait -= dt * aggression;
    if (_burst > 0) {
      if (_wait <= 0) {
        _burst--;
        _wait = _burst == 0 ? 1.7 + _rng.nextDouble() * 1.9 : (kind == DroneKind.heavy ? .13 : .17);
        if (_burst == 0) charging = 0;
        return DroneAction.shoot;
      }
    } else if (_wait <= .75) {
      // Avertissement visuel et sonore avant chaque rafale : le joueur a le temps de bouger.
      final first = charging == 0;
      charging = (1 - _wait / .75).clamp(.01, 1.0);
      if (_wait <= 0) _burst = kind == DroneKind.heavy ? 6 : 3;
      if (first) return DroneAction.charge;
    }
    return DroneAction.none;
  }

  void _steer(V3 target, double dt, double k) {
    final d = target - pos;
    final want = d.length < .05 ? V3.zero : d.normalized * (kind.speed * k * math.min(1, d.length / .8 + .25));
    vel = V3.lerp(vel, want, math.min(1, dt * 2.6));
    pos = pos + vel * dt;
  }

  void destroy() {
    dying = 0;
    charging = 0;
    vel = vel * .6 + V3((_rng.nextDouble() - .5) * 2, (_rng.nextDouble() - .5) * 2, 1.4);
  }

  /// Image à afficher : 0 = de face, 8 = de dos (pas de 22,5°), et miroir si le drone regarde vers la droite.
  (int, bool) facing(V3 right) {
    // En combat il garde le joueur en ligne de mire et penche un peu vers son déplacement.
    final toward = V3(-pos.x, -pos.y, 0).normalized;
    final look = (toward * 1.5 + V3(vel.x, vel.y, 0) * .55).normalized.rotated(V3.up, spin);
    final a = look.angleTo(toward);
    return ((a / (math.pi / 8)).round().clamp(0, 8), look.dot(right) > 0);
  }
}
