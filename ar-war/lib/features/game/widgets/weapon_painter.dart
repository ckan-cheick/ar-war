import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/sprite_store.dart';
import 'package:ar_war/features/game/widgets/world_painter.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';

/// Arme en vue subjective, flamme de bouche, point rouge, lunette, viseur et voile de dégâts.
class WeaponPainter extends CustomPainter {
  WeaponPainter({required this.engine, required this.sprites, required this.light, required super.repaint});
  final GameEngine engine;
  final SpriteStore sprites;
  final SceneLight Function() light;

  @override
  void paint(Canvas canvas, Size size) {
    if (!sprites.ready) return;
    final aspect = size.width / size.height;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.height);
    if (engine.alive) {
      if (engine.scoped) {
        _scope(canvas, aspect);
      } else {
        _weapon(canvas, aspect);
      }
      _crosshair(canvas);
    }
    _damage(canvas, aspect);
    canvas.restore();
  }

  void _weapon(Canvas c, double aspect) {
    final frames = sprites.weapons[engine.ammo.id];
    final f = frames?[engine.weaponFrame] ?? frames?['hip_0'];
    if (f == null) return;
    final e = engine, hip = 1 - e.aim * .85;
    final down = Curves.easeInOut.transform(1 - (1 - e.swap * 2).abs().clamp(0, 1)) * .75;
    final bob = Offset(math.sin(e.bob) * .004, math.sin(e.bob * 2).abs() * .005) * (1 + e.moving * 3) * hip;
    final shift = e.sway * hip + bob + e.recoil * (.35 + .65 * e.aim) + Offset(0, down);
    final since = e.sinceShot, firing = since < .055;
    c
      ..save()
      ..translate(shift.dx, shift.dy)
      ..rotate(e.sway.dx * .5 * hip + down * .35);

    if (firing) {
      // La flamme est derrière l'arme : la carcasse la cache naturellement en visée.
      final power = e.spec.flame * (1 - e.aim * .45);
      final w = sprites.flash.width / 4, i = e.shots % 4;
      c
        ..save()
        ..translate(f.muzzle.dx, f.muzzle.dy)
        ..rotate(e.shots * 2.4);
      final glow = power * 1.7;
      c
        ..drawCircle(Offset.zero, glow, Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(Offset.zero, glow, [GameColors.accent.withValues(alpha: .40), GameColors.accent.withValues(alpha: 0)]))
        ..drawImageRect(sprites.flash, Rect.fromLTWH(w * i, 0, w, sprites.flash.height.toDouble()), Rect.fromCenter(center: Offset.zero, width: power, height: power),
            Paint()..blendMode = BlendMode.plus..filterQuality = FilterQuality.medium)
        ..restore();
    }
    if (since > .03 && since < .75) {
      final t = (since - .03) / .72, w = sprites.smoke.width / 4, s = .12 + t * .30;
      c.drawImageRect(sprites.smoke, Rect.fromLTWH(w * (e.shots % 4), 0, w, sprites.smoke.height.toDouble()),
          Rect.fromCenter(center: f.muzzle + Offset(.02 * t, -.12 * t), width: s, height: s), Paint()..color = GameColors.ink.withValues(alpha: (1 - t) * .30));
    }
    c.drawImageRect(
      f.image,
      Rect.fromLTWH(0, 0, f.image.width.toDouble(), f.image.height.toDouble()),
      f.rect,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = light().filter(boost: firing ? .32 * (1 - since / .055) : 0),
    );
    // Douilles en laiton : elles sortent de la culasse, à droite.
    final port = Offset.lerp(f.muzzle, f.rect.center, .5)!;
    for (final s in e.shells) {
      _shell(c, port + s.pos, s);
    }
    // Point rouge projeté dans la lentille.
    if (e.aim > .85 && e.reload == null && !e.spec.scoped) {
      final a = (e.aim - .85) / .15;
      c
        ..drawCircle(Offset.zero, .022, Paint()..blendMode = BlendMode.plus..shader = ui.Gradient.radial(Offset.zero, .022, [GameColors.danger.withValues(alpha: .55 * a), GameColors.danger.withValues(alpha: 0)]))
        ..drawCircle(Offset.zero, .0042, Paint()..color = GameColors.danger.withValues(alpha: a));
      if (e.ammo.id != WeaponId.pistol) c.drawCircle(Offset.zero, .036, Paint()..style = PaintingStyle.stroke..strokeWidth = .0022..color = GameColors.danger.withValues(alpha: .8 * a));
    }
    c.restore();
  }

  void _shell(Canvas c, Offset at, Shell s) {
    final k = (.42 + light().level * 1.05).clamp(.42, 1.15);
    // Vue de biais, elle paraît plus courte selon sa rotation.
    final long = s.length * (.45 + .55 * math.cos(s.angle * .7).abs()), wide = s.length * .24;
    Color lit(Color v) => Color.lerp(GameColors.ink, v, k.clamp(0, 1).toDouble())!;
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(s.angle)
      ..drawRRect(
          RRect.fromRectAndCorners(Rect.fromCenter(center: Offset.zero, width: long, height: wide), topRight: Radius.circular(wide * .35), bottomRight: Radius.circular(wide * .35)),
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, -wide / 2), Offset(0, wide / 2),
                [
              for (final v in s.hull
                  ? const [GameColors.hullDark, GameColors.hull, GameColors.hullLight, GameColors.hull, GameColors.hullDark]
                  : const [GameColors.brassDark, GameColors.brass, GameColors.brassLight, GameColors.brass, GameColors.brassDark])
                lit(v),
            ], [0, .22, .38, .62, 1]))
      ..drawRect(Rect.fromLTWH(-long / 2, -wide * .56, long * (s.hull ? .26 : .07), wide * 1.12), Paint()..color = lit(GameColors.brass))
      ..drawRect(Rect.fromLTWH(-long / 2 + long * .07, -wide * .5, long * .05, wide), Paint()..color = lit(GameColors.brassDark))
      ..restore();
  }

  void _scope(Canvas c, double aspect) {
    final o = engine.sway * .8 + engine.recoil + Offset(math.sin(engine.time * .9) * .004, math.cos(engine.time * .7) * .004);
    const r = .455;
    final full = Rect.fromCenter(center: Offset.zero, width: aspect * 1.1, height: 1.1);
    c
      ..drawPath(Path.combine(PathOperation.difference, Path()..addRect(full), Path()..addOval(Rect.fromCircle(center: o, radius: r))), Paint()..color = GameColors.ink)
      ..drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, [GameColors.lens.withValues(alpha: 0), GameColors.lens.withValues(alpha: .10), GameColors.ink.withValues(alpha: .96)], [0, .80, 1]));
    final line = Paint()..color = GameColors.ink.withValues(alpha: .9)..strokeWidth = .0022;
    final thick = Paint()..color = GameColors.ink..strokeWidth = .009;
    for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
      c
        ..drawLine(o + d * .012, o + d * .24, line)
        ..drawLine(o + d * .24, o + d * r, thick);
      final n = Offset(-d.dy, d.dx);
      for (var i = 1; i <= 5; i++) {
        final s = i.isEven ? .010 : .006;
        c.drawLine(o + d * (.04 * i) - n * s, o + d * (.04 * i) + n * s, line);
      }
    }
    c.drawCircle(o, .0035, Paint()..color = GameColors.danger);
    if (engine.sinceShot < .06) c.drawRect(full, Paint()..color = GameColors.critical.withValues(alpha: .22 * (1 - engine.sinceShot / .06)));
  }

  void _crosshair(Canvas c) {
    final e = engine;
    if (e.aim < .5 && e.reload == null && e.swap == 0) {
      final gap = .014 + (e.spread + e.spec.pelletSpread * .8) * .9 + (e.sinceShot < .15 ? .012 * (1 - e.sinceShot / .15) : 0);
      final p = Paint()
        ..color = (e.locked ? GameColors.danger : GameColors.hud).withValues(alpha: 1 - e.aim * 2)
        ..strokeWidth = .0042
        ..strokeCap = StrokeCap.round;
      c.drawCircle(e.recoil, .003, p);
      for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
        c.drawLine(e.recoil + d * gap, e.recoil + d * (gap + .020), p);
      }
    }
    if (e.hitMark > 0) {
      final a = e.hitMark.clamp(0.0, 1.0), k = 1 + (e.hitMark - .6).clamp(0, 1) * .5;
      final p = Paint()
        ..color = (e.hitMarkKill ? GameColors.danger : GameColors.hud).withValues(alpha: a)
        ..strokeWidth = e.hitMarkKill ? .0068 : .005
        ..strokeCap = StrokeCap.round;
      for (final d in const [Offset(.707, .707), Offset(-.707, .707), Offset(.707, -.707), Offset(-.707, -.707)]) {
        c.drawLine(d * .022 * k, d * .046 * k, p);
      }
    }
  }

  void _damage(Canvas c, double aspect) {
    final e = engine;
    final lack = (1 - e.hp / 190).clamp(0.0, 1.0);
    final pulse = .82 + .18 * math.sin(e.time * 7.5);
    final a = math.max(e.hurtFlash, e.alive ? lack * pulse : 1.0).clamp(0.0, 1.0);
    final full = Rect.fromCenter(center: Offset.zero, width: aspect, height: 1);
    if (a > .01) {
      // Plus la santé baisse, plus le voile se referme vers le centre.
      final k = 1.35 - .35 * math.max(lack, e.hurtFlash * .7);
      c.drawImageRect(sprites.hurt, Rect.fromLTWH(0, 0, sprites.hurt.width.toDouble(), sprites.hurt.height.toDouble()),
          Rect.fromCenter(center: Offset.zero, width: aspect * k, height: k), Paint()..color = GameColors.ink.withValues(alpha: a)..filterQuality = FilterQuality.low);
    }
    if (lack > 0 || !e.alive) {
      c.drawRect(full, Paint()..shader = ui.Gradient.radial(Offset.zero, aspect * .58, [GameColors.ink.withValues(alpha: 0), GameColors.ink.withValues(alpha: .62 * (e.alive ? lack : 1))]));
    }
    if (e.sinceHurt < 1.1 && e.alive) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .014
        ..color = GameColors.danger.withValues(alpha: .9 * (1 - e.sinceHurt / 1.1));
      c.drawArc(Rect.fromCircle(center: Offset.zero, radius: .27), e.hurtFrom - math.pi / 2 - .32, .64, false, p);
    }
  }

  @override
  bool shouldRepaint(WeaponPainter old) => old.engine != engine || old.sprites != sprites;
}
