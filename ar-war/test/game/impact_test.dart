import 'dart:io';
import 'dart:typed_data';

import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/math3d.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/features/game/widgets/decals.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'harness.dart';

void main() {
  setUpAll(bootServices);

  testWidgets('rafale dans un mur : impacts, poussière, éclats et douilles', (t) async {
    await openApp(t, AppRoutes.game, arguments: const MatchSetup(mode: GameMode.training, weapon: WeaponId.rifle), size: const Size(844, 390));
    final c = Get.find<GameController>();
    for (var i = 0; i < 80 && !c.ready.value; i++) {
      await settle(t, rounds: 1);
    }
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final g = c.engine..surfaceColor = (_) => 0xFFB9AE9C;
    g.setTrigger(true);
    for (var i = 0; i < 22; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await shot(t, 'impact_rafale');
    expect(g.effects.where((e) => e.kind == EffectKind.hole).length, greaterThan(3));
    expect(g.effects.any((e) => e.kind == EffectKind.chip), isTrue);
    expect(g.shells, isNotEmpty);
    g.setTrigger(false);
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await shot(t, 'impact_apres');
    // Il ne reste que les trous : plus de poussière, d'éclats, de douilles ni de secousse.
    expect(g.effects.where((e) => e.kind != EffectKind.hole), isEmpty);
    expect(g.shells, isEmpty);
    expect(g.shake, 0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('un impact accroché au mur ne s\'efface pas plus vite en marchant', () {
    final g = GameEngine(mode: GameMode.training, primary: WeaponId.pistol, seed: 1)..moving = 1;
    final fixed = Effect(EffectKind.hole, const V3(0, 4, 0), life: 45)..anchored = true, loose = Effect(EffectKind.hole, const V3(0, 4, 0), life: 45);
    g.effects.addAll([fixed, loose]);
    for (var i = 0; i < 10; i++) {
      g.tick(.05);
    }
    expect(fixed.age, closeTo(.5, 1e-6));
    expect(loose.age, greaterThan(fixed.age * 2));
  });

  test('un trou reste net un instant, puis s\'efface en 2 secondes', () {
    final g = GameEngine(mode: GameMode.training, primary: WeaponId.pistol, seed: 1), hole = Effect(EffectKind.hole, const V3(0, 4, 0), life: Effect.holeLife);
    g.effects.add(hole);
    void wait(double seconds) {
      for (var i = 0; i < (seconds / .05).round(); i++) {
        g.tick(.05);
      }
    }

    wait(.9);
    expect(Decals.opacity(hole), 1);
    wait(.6);
    expect(Decals.opacity(hole), inExclusiveRange(.2, .8));
    wait(.6);
    expect(g.effects, isEmpty);
  });

  test('la version affichée est celle de l\'application', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: ${AppTexts.version}+'));
  });

  test('la couleur du mur est relevée au bon endroit de l\'image', () {
    const w = 320, h = 180;
    final b = Uint8List(w * h * 3 ~/ 2)..fillRange(0, w * h, 120)..fillRange(w * h, w * h * 3 ~/ 2, 128);
    // Moitié droite rouge.
    for (var y = 0; y < h; y++) {
      for (var x = w ~/ 2; x < w; x++) {
        b[y * w + x] = 76;
        final uv = w * h + (y >> 1) * w + (x & ~1);
        b[uv] = 255;
        b[uv + 1] = 85;
      }
    }
    int color(int rotation, Offset at) => BodyCamera.averageColor(LumaFrame(b, w, h, w, rotation), at)!;
    expect(color(0, const Offset(80, 90)), 0xFF787878);
    expect(color(0, const Offset(240, 90)) >> 16 & 255, greaterThan(230));
    expect(color(180, const Offset(80, 90)) >> 16 & 255, greaterThan(230));
  });
}
