import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ar_war/features/game/engine/body_target.dart';
import 'package:ar_war/features/game/engine/drone.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/services/sprite_store.dart';
import 'package:ar_war/features/game/widgets/decals.dart';
import 'package:ar_war/features/game/widgets/quad_batch.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';

/// Lumière ambiante mesurée par la caméra, appliquée à tout ce qui est virtuel.
class SceneLight {
  const SceneLight([this.level = .55, this.red = 1, this.blue = 1]);
  final double level, red, blue;

  ColorFilter filter({double boost = 0, double flash = 0}) {
    final k = (.42 + level * 1.05).clamp(.42, 1.18) + boost;
    final f = flash * 170;
    return ColorFilter.matrix([
      k * red + boost * .3, 0, 0, 0, f, //
      0, k, 0, 0, f * .9,
      0, 0, k * blue - boost * .2, 0, f * .8,
      0, 0, 0, 1, 0,
    ]);
  }
}

/// Tout ce qui est posé dans le monde réel : impacts, ravitaillement, drones, explosions.
class WorldPainter extends CustomPainter {
  WorldPainter({required this.engine, required this.sprites, required this.light, required super.repaint, this.thermal = false});

  /// Vision thermique : les personnes et les moteurs rayonnent.
  final bool thermal;
  final GameEngine engine;
  final SpriteStore sprites;
  final SceneLight Function() light;
  final _decals = Decals();
  final _dusts = QuadBatch(), _chips = QuadBatch(), _clouds = QuadBatch();

  static final _paint = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    if (!sprites.ready) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.height)
      ..translate(engine.shakeOffset.dx, engine.shakeOffset.dy)
      ..scale(engine.shakeZoom);
    final l = light();
    final rig = engine.rig;

    if (thermal) _heat(canvas, rig);
    _decals.draw(canvas, engine, rig, sprites, (tint, alpha) => shade(tint, l, 1.25, alpha));
    for (final p in engine.pickups) {
      _pickup(canvas, rig, p, l, size.width / size.height);
    }
    for (final g in engine.thrown) {
      final p = rig.project(g.pos);
      if (p == null) continue;
      final h = .16 / p.depth * rig.focal;
      canvas
        ..save()
        ..translate(p.pos.dx, p.pos.dy)
        ..rotate(g.spin);
      _image(canvas, sprites.grenades[g.kind]!, h, l.filter());
      canvas.restore();
    }
    // Du plus loin au plus proche : la fumée cache les drones qui sont derrière elle.
    final order = <(double, Object)>[for (final d in engine.drones) (d.distance, d), for (final s in engine.clouds) (s.pos.length, s)]..sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, o) in order) {
      if (o is Drone) _drone(canvas, rig, o, l);
      if (o is SmokeCloud) _cloud(canvas, rig, o, l);
    }
    for (final e in engine.effects) {
      switch (e.kind) {
        case EffectKind.dust:
          _dust(rig, e, l);
        case EffectKind.chip:
          _chip(rig, e, l);
        case EffectKind.smoke:
          _smoke(canvas, rig, e, l);
        case EffectKind.explosion:
          _explosion(canvas, rig, e);
        case EffectKind.flare:
          _flare(canvas, rig, e);
        case EffectKind.spark || EffectKind.debris:
          _spark(canvas, rig, e);
        case EffectKind.tracer:
          _tracer(canvas, rig, e);
        case EffectKind.hole || EffectKind.scorch:
          break;
      }
    }
    _chips.draw(canvas);
    _dusts.draw(canvas, sprites.smoke);
    _muzzleLight(canvas, size.width / size.height);
    canvas.restore();
  }

  /// Chaleur du corps : des halos doux sur les points détectés, que le filtre thermique rend jaunes.
  void _heat(Canvas c, CameraRig rig) {
    final b = engine.bodyAt(engine.time - GameEngine.displayDelay);
    if (b == null) return;
    Offset? at(int i) {
      final r = b.rays[i];
      return r == null ? null : rig.project(r * 4)?.pos;
    }

    final ls = at(Joint.leftShoulder), rs = at(Joint.rightShoulder);
    if (ls == null || rs == null) return;
    final lh = at(Joint.leftHip), rh = at(Joint.rightHip), top = (ls + rs) / 2;
    final low = lh != null && rh != null ? (lh + rh) / 2 : top + Offset(0, (ls - rs).distance * 1.4);
    final size = math.max((ls - rs).distance, (low - top).distance * .62);
    void glow(Offset? o, double r, double a) {
      if (o == null) return;
      c.drawCircle(o, r, Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(o, r, [GameColors.hud.withValues(alpha: a), GameColors.hud.withValues(alpha: a * .75), GameColors.hud.withValues(alpha: 0)], [0, .45, 1]));
    }

    glow(at(Joint.nose), size * .55, .60);
    for (final t in const [.05, .5, .95]) {
      glow(Offset.lerp(top, low, t), size * .75, .34);
    }
    for (final (i, j) in const [
      (Joint.leftShoulder, Joint.leftElbow), (Joint.leftElbow, Joint.leftWrist), (Joint.rightShoulder, Joint.rightElbow), (Joint.rightElbow, Joint.rightWrist),
      (Joint.leftHip, Joint.leftKnee), (Joint.leftKnee, Joint.leftAnkle), (Joint.rightHip, Joint.rightKnee), (Joint.rightKnee, Joint.rightAnkle),
    ]) {
      final p = at(i), q = at(j);
      if (p == null || q == null) continue;
      glow(Offset.lerp(p, q, .5), size * .34, .26);
      glow(q, size * .28, .24);
    }
  }

  /// Nuage de fumée : de grosses bouffées qui tournent lentement, dessinées en une seule fois.
  void _cloud(Canvas c, CameraRig rig, SmokeCloud s, SceneLight l) {
    final w = sprites.smoke.width / 4, grow = .30 + .70 * Curves.easeOutCubic.transform((s.age / 1.4).clamp(0, 1)), n = engine.light ? 9 : 14;
    // Cœur opaque : c'est lui qui cache la personne, les bouffées lui donnent son relief.
    final core = rig.project(s.pos);
    if (core != null && core.pos.distance < 3) {
      final r = SmokeCloud.radius * 1.15 * grow / core.depth * rig.focal, tone = Color(shade(null, l, 1, 1));
      Color at(double a) => tone.withValues(alpha: a * s.density);
      c
        ..save()
        ..translate(core.pos.dx, core.pos.dy)
        ..scale(1, 1.15)
        ..drawCircle(Offset.zero, r, Paint()..shader = ui.Gradient.radial(Offset.zero, r, [at(.97), at(.93), at(.55), at(0)], [0, .45, .75, 1]))
        ..restore();
    }
    for (var i = 0; i < n; i++) {
      // Réparties en spirale, donc sans trou au milieu.
      final a = i * 2.4 + s.seed + s.age * .10, r = SmokeCloud.radius * .82 * math.sqrt((i + .5) / n) * grow;
      final side = V3(s.pos.y, -s.pos.x, 0).normalized;
      final o = rig.project(s.pos + side * (math.cos(a) * r) + V3(0, 0, math.sin(a) * r * 1.05 + s.age * .02));
      if (o == null || o.pos.distance > 3) continue;
      final h = (.95 + .35 * ((s.seed + i * 7) % 5) / 4) * grow / o.depth * rig.focal * .72, spin = a * 1.7 + s.age * (i.isEven ? .22 : -.18);
      final x = Offset(math.cos(spin) * h, math.sin(spin) * h);
      _clouds.add(o.pos, x, Offset(-x.dy, x.dx), Rect.fromLTWH(w * ((s.seed + i) % 4), 0, w, sprites.smoke.height.toDouble()), shade(null, l, 1, s.density * (engine.light ? .95 : .85)));
    }
    _clouds.draw(c, sprites.smoke);
  }

  void _flare(Canvas c, CameraRig rig, Effect e) {
    final o = rig.project(e.pos);
    if (o == null) return;
    final r = e.size * (1 + e.t) / o.depth * rig.focal, a = (1 - e.t) * (1 - e.t);
    c.drawCircle(o.pos, r, Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(o.pos, r, [GameColors.hud.withValues(alpha: a), GameColors.hud.withValues(alpha: a * .55), GameColors.hud.withValues(alpha: 0)], [0, .3, 1]));
  }

  void _image(Canvas c, ui.Image i, double h, ColorFilter? f, {Rect? src, double alpha = 1, BlendMode mode = BlendMode.srcOver}) {
    final s = src ?? Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble());
    final w = h * s.width / s.height;
    _paint
      ..colorFilter = f
      ..color = GameColors.ink.withValues(alpha: alpha.clamp(0, 1))
      ..blendMode = mode;
    c.drawImageRect(i, s, Rect.fromCenter(center: Offset.zero, width: w, height: h), _paint);
  }

  /// Ombre douce : un simple dégradé, bien moins cher qu'un flou quand l'objet est proche.
  void _shadow(Canvas c, Offset at, double w, double h, Color color) => c
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(w / 2, h / 2)
    ..drawCircle(Offset.zero, 1, Paint()..shader = ui.Gradient.radial(Offset.zero, 1, [color, color.withValues(alpha: color.a * .7), color.withValues(alpha: 0)], [0, .45, 1]))
    ..restore();

  static Color _tone(PickupKind k) => switch (k) {
        PickupKind.medkit => GameColors.heal,
        PickupKind.armor => GameColors.ally,
        PickupKind.piercing => GameColors.danger,
        PickupKind.ammo || PickupKind.grenade => GameColors.low,
      };

  /// Ravitaillement qui flotte : halo de sa couleur, léger balancement, et rappel au bord de l'écran quand on ne le voit pas.
  void _pickup(Canvas c, CameraRig rig, Pickup p, SceneLight l, double aspect) {
    final image = sprites.pickups[p.kind]!, tone = _tone(p.kind);
    // Il clignote avant de disparaître.
    final alpha = p.left < 5 && (p.left * 4).floor().isOdd ? .35 : 1.0;
    final at = p.shown, edge = aspect / 2 - .34;
    if (at == null || at.dx.abs() > aspect / 2 + .06 || at.dy.abs() > .56) {
      final right = p.pos.dot(rig.right) > 0;
      final o = Offset(right ? edge : -edge, at == null ? 0 : at.dy.clamp(-.16, .04)), tip = right ? .075 : -.075;
      c
        ..drawCircle(o, .052, Paint()..color = GameColors.plate)
        ..drawPath(
            Path()
              ..moveTo(o.dx + tip, o.dy)
              ..lineTo(o.dx + tip * .74, o.dy - .017)
              ..lineTo(o.dx + tip * .74, o.dy + .017)
              ..close(),
            Paint()..color = tone.withValues(alpha: alpha))
        ..save()
        ..translate(o.dx, o.dy);
      _image(c, image, .055, null, alpha: alpha);
      c.restore();
      return;
    }
    final grow = Curves.easeOutBack.transform((p.age / .35).clamp(0, 1));
    final h = .29 / p.pos.length * rig.focal * grow, o = at + Offset(0, math.sin(p.age * 2) * .010);
    if (h < .01) return;
    final r = h * .80;
    c
      ..save()
      ..translate(o.dx, o.dy)
      ..drawCircle(Offset.zero, r * 1.15, Paint()..shader = ui.Gradient.radial(Offset.zero, r * 1.15, [tone.withValues(alpha: .34 * alpha), tone.withValues(alpha: .12 * alpha), tone.withValues(alpha: 0)], [0, .6, 1]));
    _image(c, image, image.width > image.height ? h * .80 : h, l.filter(boost: .12), alpha: alpha);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .004
      ..color = tone.withValues(alpha: .55 * alpha);
    c.drawCircle(Offset.zero, r, ring);
    if (p.focus > 0) {
      c.drawArc(Rect.fromCircle(center: Offset.zero, radius: r), -math.pi / 2, p.focus * 2 * math.pi, false,
          ring..color = GameColors.hud..strokeWidth = .011);
    }
    c.restore();
  }

  void _drone(Canvas c, CameraRig rig, Drone d, SceneLight l) {
    final o = rig.project(d.pos);
    if (o == null || o.pos.distance > 2.5) return;
    final h = Drone.imageHeight * d.kind.scale / o.depth * rig.focal;
    // Ombre au sol, sous le drone.
    final ground = rig.project(V3(d.pos.x, d.pos.y, -GameEngine.eyeHeight));
    if (ground != null && d.alive) {
      _shadow(c, ground.pos, h * 1.4, h * .42, GameColors.ink.withValues(alpha: .28));
    }
    final (index, mirrored) = d.facing(rig.right);
    final roll = -d.vel.dot(rig.right) * .07 + math.sin(d.age * 9) * .008;
    c
      ..save()
      ..translate(o.pos.dx, o.pos.dy)
      ..rotate(roll + d.spin * .5);
    if (mirrored) c.scale(-1, 1);
    final burn = d.dying == null ? 0.0 : -.25;
    _image(c, sprites.drones[d.kind]![index], h, l.filter(boost: burn, flash: math.max(d.hitFlash * .8, thermal ? .55 : 0)), alpha: 1 - ((d.dying ?? 0) / 1.3 - .6).clamp(0, 1) * 2.5);
    // Œil qui se charge avant le tir : le signal pour bouger.
    if (d.charging > 0 && index < 4) {
      final g = Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(Offset.zero, h * (.10 + .24 * d.charging), [GameColors.danger.withValues(alpha: d.charging), GameColors.danger.withValues(alpha: 0)]);
      c.drawCircle(Offset.zero, h * .34, g);
    }
    c.restore();
    if (d.alive && d.hp < d.kind.hp) {
      final w = math.max(.05, h * .6), y = o.pos.dy - h * .42;
      final bar = Rect.fromLTWH(o.pos.dx - w / 2, y, w, .007);
      c
        ..drawRect(bar, Paint()..color = GameColors.shade)
        ..drawRect(Rect.fromLTWH(bar.left, y, w * (d.hp / d.kind.hp), .007), Paint()..color = GameColors.enemy);
    }
  }

  /// Couleur qui multiplie une planche grise : celle du support touché, ou sans caméra un gris éclairé par la pièce.
  static int shade(int? tint, SceneLight l, double gain, double alpha) {
    final grey = (.42 + l.level * 1.05).clamp(.42, 1.0) * .78 * 255;
    int k(int shift, double tone) => (tint == null ? grey * tone : (tint >> shift & 255) * gain).round().clamp(0, 255);
    return (alpha.clamp(0.0, 1.0) * 255).round() << 24 | k(16, l.red) << 16 | k(8, 1) << 8 | k(0, l.blue);
  }

  void _dust(CameraRig rig, Effect e, SceneLight l) {
    final o = rig.project(e.pos);
    if (o == null || o.pos.distance > 2) return;
    final w = sprites.smoke.width / 4, grow = 1 - math.pow(1 - e.t, 3).toDouble();
    final appear = (e.age / .04).clamp(0.0, 1.0), fade = math.pow(1 - e.t, 1.6).toDouble();
    final h = e.size * (.25 + grow * 1.25) / o.depth * rig.focal / 2, a = e.seed + e.t * .35;
    final x = Offset(math.cos(a) * h, math.sin(a) * h);
    _dusts.add(o.pos, x, Offset(-x.dy, x.dx), Rect.fromLTWH(w * (e.seed % 4), 0, w, sprites.smoke.height.toDouble()), shade(e.tint, l, 1.35, appear * fade * .62));
  }

  void _chip(CameraRig rig, Effect e, SceneLight l) {
    final o = rig.project(e.pos);
    if (o == null) return;
    final r = e.size / o.depth * rig.focal, still = e.vel.length == 0, turn = still ? e.seed * 1.0 : e.seed + e.age * (8 + e.seed % 17);
    // Un éclat est un petit morceau irrégulier qui montre tour à tour ses faces claires et sombres.
    final tint = e.tint, base = tint == null ? Color.lerp(GameColors.ink, GameColors.hud, .25 + l.level * .5)! : Color(tint);
    final face = still ? .5 : .5 + .5 * math.sin(turn * 1.7);
    final color = Color.lerp(Color.lerp(base, GameColors.ink, .45)!, Color.lerp(base, GameColors.hud, .22)!, face)!;
    final flat = still ? .45 : .55 + .45 * math.cos(turn).abs();
    Offset corner(int i) {
      final a = turn + i * 1.571, k = r * (.6 + ((e.seed * (i + 3)) % 7) / 12);
      return o.pos + Offset(math.cos(a) * k, math.sin(a) * k * flat);
    }

    _chips.quad(corner(0), corner(1), corner(2), corner(3), Rect.zero, color.withValues(alpha: ((1 - e.t) * 4).clamp(0, 1)).toARGB32());
  }

  /// La flamme éclaire un instant tout ce qui est proche, y compris l'image réelle.
  void _muzzleLight(Canvas c, double aspect) {
    final s = engine.sinceShot;
    if (s > .05 || !engine.alive) return;
    final a = .20 * (1 - s / .05), at = Offset(aspect * .12, .22);
    c.drawRect(Rect.fromCenter(center: Offset.zero, width: aspect * 1.05, height: 1.05), Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(at, aspect * .62, [GameColors.spark.withValues(alpha: a), GameColors.accent.withValues(alpha: a * .25), GameColors.accent.withValues(alpha: 0)], [0, .45, 1]));
  }

  void _smoke(Canvas c, CameraRig rig, Effect e, SceneLight l) {
    final o = rig.project(e.pos);
    if (o == null) return;
    final w = sprites.smoke.width / 4;
    c
      ..save()
      ..translate(o.pos.dx, o.pos.dy)
      ..rotate(e.seed + e.t * .5);
    _image(c, sprites.smoke, e.size * (.45 + e.t) / o.depth * rig.focal, l.filter(), src: Rect.fromLTWH(w * (e.seed % 4), 0, w, sprites.smoke.height.toDouble()), alpha: (1 - e.t) * .75);
    c.restore();
  }

  void _explosion(Canvas c, CameraRig rig, Effect e) {
    final o = rig.project(e.pos);
    if (o == null) return;
    final i = (e.t * 20).floor().clamp(0, 19), w = sprites.explosion.width / 5, h = sprites.explosion.height / 4;
    final size = e.size * 1.5 / o.depth * rig.focal;
    c
      ..save()
      ..translate(o.pos.dx, o.pos.dy);
    if (e.t < .22) {
      c.drawCircle(Offset.zero, size * 1.3, Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(Offset.zero, size * 1.3, [GameColors.accent.withValues(alpha: .65 * (1 - e.t / .22)), GameColors.accent.withValues(alpha: 0)]));
    }
    c.rotate(e.seed.toDouble());
    _image(c, sprites.explosion, size, null, src: Rect.fromLTWH(w * (i % 5), h * (i ~/ 5), w, h));
    c.restore();
  }

  void _spark(Canvas c, CameraRig rig, Effect e) {
    final a = rig.project(e.pos), b = rig.project(e.pos - e.vel * .022);
    if (a == null || b == null) return;
    final hot = e.kind == EffectKind.spark;
    c.drawLine(b.pos, a.pos, Paint()
      ..strokeWidth = (hot ? .010 : .022) / a.depth * rig.focal
      ..strokeCap = StrokeCap.round
      ..blendMode = hot ? BlendMode.plus : BlendMode.srcOver
      ..color = (hot ? GameColors.spark : GameColors.ink).withValues(alpha: 1 - e.t));
  }

  void _tracer(Canvas c, CameraRig rig, Effect e) {
    final from = e.pos, to = e.to!;
    final head = V3.lerp(from, to, math.min(1, e.t * 1.3)), tail = V3.lerp(from, to, math.max(0, e.t * 1.3 - .45));
    final a = rig.project(tail), b = rig.project(head);
    if (a == null || b == null) return;
    c.drawLine(a.pos, b.pos, Paint()
      ..strokeCap = StrokeCap.round
      ..blendMode = BlendMode.plus
      ..strokeWidth = .012
      ..shader = ui.Gradient.linear(a.pos, b.pos, [GameColors.danger.withValues(alpha: 0), GameColors.tracer]));
  }

  @override
  bool shouldRepaint(WorldPainter old) => old.engine != engine || old.sprites != sprites || old.thermal != thermal;
}

/// Hangar à 360° affiché quand la caméra n'est pas disponible : le jeu reste jouable.
class RoomPainter extends CustomPainter {
  RoomPainter({required this.engine, required this.sprites, required super.repaint});
  final GameEngine engine;
  final SpriteStore sprites;

  /// Grille posée sur l'écran : ses points et ses triangles ne changent pas, seule la partie du décor visée change.
  static const _nx = 36, _ny = 18, _points = (_nx + 1) * (_ny + 1);
  static final _index = () {
    final idx = Uint16List(_nx * _ny * 6);
    var n = 0;
    for (var j = 0; j < _ny; j++) {
      for (var i = 0; i < _nx; i++) {
        final a = j * (_nx + 1) + i;
        idx.setAll(n, [a, a + 1, a + _nx + 1, a + 1, a + _nx + 2, a + _nx + 1]);
        n += 6;
      }
    }
    return idx;
  }();
  final _pos = Float32List(_points * 2), _tex = Float32List(_points * 2);
  Size? _size;
  ui.Image? _room;
  Paint? _fill;

  @override
  void paint(Canvas canvas, Size size) {
    final room = sprites.room;
    if (room == null) {
      canvas.drawRect(Offset.zero & size, Paint()..color = GameColors.ink);
      return;
    }
    const nx = _nx, ny = _ny;
    final rig = engine.rig, aspect = size.width / size.height, w = room.width.toDouble(), h = room.height.toDouble();
    if (_size != size) {
      _size = size;
      for (var k = 0; k < _points; k++) {
        _pos[k * 2] = size.width * (k % (nx + 1)) / nx;
        _pos[k * 2 + 1] = size.height * (k ~/ (nx + 1)) / ny;
      }
    }
    if (_fill == null || !identical(room, _room)) {
      _room = room;
      _fill = Paint()
        ..filterQuality = FilterQuality.medium
        ..shader = ImageShader(room, TileMode.repeated, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    }
    var n = 0;
    double? rowStart;
    for (var j = 0; j <= ny; j++) {
      double? previous;
      for (var i = 0; i <= nx; i++) {
        final s = Offset((i / nx - .5) * aspect, j / ny - .5);
        final d = rig.ray(s);
        var u = math.atan2(d.x, d.y) / (2 * math.pi) + .5;
        // Pas de saut à la jointure de l'image : on déroule l'angle le long de la ligne.
        previous ??= rowStart ?? u;
        u += (previous - u).roundToDouble();
        previous = u;
        if (i == 0) rowStart = u;
        _tex[n++] = u * w;
        _tex[n++] = (.5 - math.asin(d.z.clamp(-1.0, 1.0)) / math.pi) * h;
      }
    }
    final v = ui.Vertices.raw(ui.VertexMode.triangles, _pos, textureCoordinates: _tex, indices: _index);
    canvas.drawVertices(v, BlendMode.srcOver, _fill!);
    v.dispose();
  }

  @override
  bool shouldRepaint(RoomPainter old) => old.engine != engine;
}
