import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/services/sprite_store.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';

/// Façons de voir l'image : un simple filtre de couleur, qui change l'ambiance sans éclairer une pièce noire.
enum Vision {
  normal(null),

  /// Tube intensificateur : tout en vert, lumière poussée.
  night([
    .06, .12, .02, 0, 0, //
    .42, .83, .15, 0, 14,
    .10, .20, .04, 0, 4,
    0, 0, 0, 1, 0,
  ]),

  /// Fausses couleurs : bleu et violet pour le sombre, puis rouge, orange et jaune pour le clair.
  thermal([
    .57, 1.12, .21, 0, -118, //
    .72, 1.42, .26, 0, -370,
    -.27, -.53, -.10, 0, 172,
    0, 0, 0, 1, 0,
  ]);

  const Vision(this._matrix);
  final List<double>? _matrix;
  ColorFilter? get filter => _matrix == null ? null : ColorFilter.matrix(_matrix);
  Vision get next => values[(index + 1) % values.length];
}

/// Ce qui trouble l'écran entier : grain de la vision nocturne, brouillage et éblouissement.
class ScreenEffects extends CustomPainter {
  ScreenEffects({required this.engine, required this.sprites, required this.vision, required super.repaint});
  final GameEngine engine;
  final SpriteStore sprites;
  final Vision vision;
  Paint? _grain;

  @override
  void paint(Canvas canvas, Size size) {
    if (!sprites.ready) return;
    final e = engine, full = Offset.zero & size;
    if (vision == Vision.night) {
      _noise(canvas, size, .08);
      canvas.drawRect(
          full, Paint()..shader = ui.Gradient.radial(full.center, size.width * .56, [GameColors.ink.withValues(alpha: 0), GameColors.ink.withValues(alpha: 0), GameColors.ink.withValues(alpha: .88)], [0, .52, 1]));
    }
    if (e.jammed > 0) {
      // La pièce reste un peu visible : on joue debout, il faut pouvoir marcher sans danger.
      final a = math.min(1.0, e.jammed / .6);
      _noise(canvas, size, .40 * a);
      for (var i = 0; i < 7; i++) {
        final speed = .11 + .07 * (i % 3), y = ((e.time * speed + i * .173) % 1.2 - .1) * size.height, h = size.height * (.012 + .022 * (i % 4));
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, h), Paint()..color = (i.isEven ? GameColors.ink : GameColors.ally).withValues(alpha: (i.isEven ? .60 : .22) * a));
      }
    }
    if (e.blind > 0) {
      canvas.drawRect(full, Paint()..color = GameColors.hud.withValues(alpha: math.pow(math.min(1, e.blind / 1.5), .8).toDouble()));
    }
  }

  /// Un seul rectangle rempli par l'image de grain, décalée environ vingt fois par seconde.
  void _noise(Canvas c, Size size, double alpha) {
    const side = 256.0;
    final step = (engine.time * 20).floor(), dx = (step * 97 % 256).toDouble(), dy = (step * 61 % 256).toDouble();
    _grain ??= Paint()..shader = ImageShader(sprites.noise, TileMode.repeated, TileMode.repeated, (Matrix4.identity()..scaleByDouble(side / 128, side / 128, 1, 1)).storage);
    c
      ..save()
      ..translate(-dx, -dy)
      ..drawRect(Rect.fromLTWH(dx, dy, size.width, size.height), _grain!..color = GameColors.ink.withValues(alpha: alpha))
      ..restore();
  }

  @override
  bool shouldRepaint(ScreenEffects old) => old.engine != engine || old.vision != vision;
}
