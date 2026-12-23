import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/services/sprite_store.dart';
import 'package:ar_war/features/game/widgets/quad_batch.dart';
import 'package:flutter/animation.dart';

/// Marques laissées sur le décor : trous de balle et brûlures d'explosion.
class Decals {
  /// Nombre de dessins d'impact dans la planche.
  static const kinds = 6;
  final _holes = QuadBatch(), _scorches = QuadBatch();

  /// Nette la première moitié de sa vie, puis elle s'efface.
  static double opacity(Effect e) => 1 - Curves.easeInOut.transform(((e.t - .5) / .5).clamp(0, 1));

  void _fill(GameEngine engine, CameraRig rig, ui.Size hole, ui.Size scorch, int Function(int? tint, double alpha) shade) {
    for (final e in engine.effects) {
      if (e.kind != EffectKind.hole && e.kind != EffectKind.scorch) continue;
      // Repère du support : mur vertical incliné comme le vrai, ou sol. On projette ses deux axes pour garder la perspective.
      final away = e.facing;
      final u = away.cross(V3.up), v = e.floor ? away : V3.up;
      final o = rig.project(e.pos), px = rig.project(e.pos + u * e.size), py = rig.project(e.pos + v * e.size);
      if (o == null || px == null || py == null || o.pos.distance > 2.2) continue;
      var ax = px.pos - o.pos, ay = o.pos - py.pos;
      final fade = opacity(e);
      // Sur un mur, la lumière vient toujours d'en haut : on ne tourne presque pas le relief.
      final turn = e.floor || e.kind == EffectKind.scorch ? e.seed * 1.7 : (e.seed % 100 - 50) * .008;
      final cos = math.cos(turn), sin = math.sin(turn);
      (ax, ay) = (ax * cos + ay * sin, ay * cos - ax * sin);
      if (e.kind == EffectKind.scorch) {
        _scorches.add(o.pos, ax * (.8 * scorch.width / scorch.height), ay * .8, ui.Offset.zero & scorch, (fade * 255).round() << 24 | 0xFFFFFF);
      } else {
        final w = hole.width / kinds;
        _holes.add(o.pos, ax * .5, ay * .5, ui.Rect.fromLTWH(w * (e.seed % kinds), 0, w, hole.height), shade(e.tint, fade));
      }
    }
  }

  void draw(ui.Canvas c, GameEngine engine, CameraRig rig, SpriteStore sprites, int Function(int? tint, double alpha) shade) {
    ui.Size size(ui.Image i) => ui.Size(i.width.toDouble(), i.height.toDouble());
    _fill(engine, rig, size(sprites.hole), size(sprites.scorch), shade);
    _scorches.draw(c, sprites.scorch);
    _holes.draw(c, sprites.hole);
  }
}
