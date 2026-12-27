import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/features/game/widgets/camera_view.dart';
import 'package:ar_war/features/game/widgets/game_hud.dart';
import 'package:ar_war/features/game/widgets/vision.dart';
import 'package:ar_war/features/game/widgets/weapon_painter.dart';
import 'package:ar_war/features/game/widgets/world_painter.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  final GameController c = Get.find();
  late final Ticker _ticker;

  /// La scène garde son état quand le filtre de vision s'ajoute ou s'enlève autour d'elle.
  final _scene = GlobalKey();
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = (now - _last).inMicroseconds / 1e6;
      _last = now;
      // Une saccade ne doit pas faire sauter la simulation.
      c.tick(dt.clamp(0.0, .05));
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => c.showMenu(!c.menuOpen.value),
        child: Scaffold(
          backgroundColor: GameColors.ink,
          resizeToAvoidBottomInset: false,
          body: LayoutBuilder(builder: (context, box) {
            c.aspect = box.maxWidth / box.maxHeight;
            return Obx(() {
              if (c.loadError.value != null) return _Failed(c);
              if (!c.ready.value) return _Loading(c.loading.value);
              final vision = c.vision.value, filter = vision.filter;
              final scene = Stack(key: _scene, fit: StackFit.expand, children: [
                _Backdrop(c),
                RepaintBoundary(
                    child: CustomPaint(painter: WorldPainter(engine: c.engine, sprites: c.sprites, light: () => c.light, repaint: c.frame, thermal: vision == Vision.thermal), size: Size.infinite)),
                IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: WeaponPainter(engine: c.engine, sprites: c.sprites, light: () => c.light, repaint: c.frame), size: Size.infinite))),
              ]);
              return Stack(fit: StackFit.expand, children: [
                filter == null ? scene : ColorFiltered(colorFilter: filter, child: scene),
                IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: ScreenEffects(engine: c.engine, sprites: c.sprites, vision: vision, repaint: c.frame), size: Size.infinite))),
                Listener(behavior: HitTestBehavior.opaque, onPointerMove: (e) => c.drag(e.delta, box.maxHeight)),
                // À part : sans cela, chaque secousse de l'image redessinerait aussi tous les textes et boutons.
                RepaintBoundary(child: GameHud(controller: c, onPause: () => c.showMenu(true))),
                if (c.countdown.value != null) _Countdown(c),
                if (c.menuOpen.value) _PauseMenu(c, () => c.showMenu(false)),
              ]);
            });
          }),
        ),
      );
}

/// Caméra réelle, ou hangar virtuel si elle n'est pas disponible.
class _Backdrop extends StatelessWidget {
  const _Backdrop(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: c.camera.state,
        builder: (context, state, _) => state == CameraState.live
            ? RepaintBoundary(
                child: AnimatedBuilder(
                  animation: c.frame,
                  // La secousse du tir déplace l'image réelle et le décor virtuel ensemble : les impacts restent au mur.
                  builder: (context, child) => Transform.translate(
                    offset: c.engine.shakeOffset * MediaQuery.sizeOf(context).height,
                    child: Transform.scale(scale: c.viewZoom * c.engine.shakeZoom, child: child),
                  ),
                  child: CameraView(camera: c.camera),
                ),
              )
            : RepaintBoundary(child: CustomPaint(painter: RoomPainter(engine: c.engine, sprites: c.sprites, repaint: c.frame), size: Size.infinite)),
      );
}

class _Loading extends StatelessWidget {
  const _Loading(this.progress);
  final double progress;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(GameTexts.loading, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 14),
          SizedBox(width: 220, child: LinearProgressIndicator(value: progress, minHeight: 3)),
        ]),
      );
}

class _Failed extends StatelessWidget {
  const _Failed(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(c.loadError.value!, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          SizedBox(width: 220, child: FilledButton(onPressed: c.quit, child: const Text(GameTexts.menu))),
        ]),
      );
}

class _Countdown extends StatelessWidget {
  const _Countdown(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final n = c.countdown.value ?? 0, text = Theme.of(context).textTheme;
    final warning = switch (c.camera.state.value) { CameraState.denied => GameTexts.cameraDenied, CameraState.unavailable => GameTexts.cameraMissing, _ => null };
    return IgnorePointer(
      child: Stack(alignment: Alignment.center, children: [
        TweenAnimationBuilder<double>(
          key: ValueKey(n),
          tween: Tween(begin: 1.35, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (_, k, child) => Transform.scale(scale: k, child: child),
          child: Text(n > 0 ? '$n' : 'FEU !', style: text.displayLarge?.copyWith(color: GameColors.hud, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, fontSize: 88)),
        ),
        if (warning != null)
          Align(
            alignment: const Alignment(0, -.6),
            child: ColoredBox(color: GameColors.plate, child: Padding(padding: const EdgeInsets.all(10), child: Text(warning, style: text.bodyMedium?.copyWith(color: GameColors.hud)))),
          ),
      ]),
    );
  }
}

class _PauseMenu extends StatelessWidget {
  const _PauseMenu(this.c, this.onResume);
  final GameController c;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final s = c.session, text = Theme.of(context).textTheme;
    return ColoredBox(
      color: GameColors.plate,
      child: Center(
        child: SingleChildScrollView(
          child: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s == null ? GameTexts.pause : modeName(GameMode.duel), textAlign: TextAlign.center, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              if (s != null) ...[ScoreTable(players: s.ranking, myId: s.myId, teams: s.rules.teams), const SizedBox(height: 12)],
              FilledButton(onPressed: onResume, child: const Text(GameTexts.resume)),
              SizedBox(height: context.gap(12)),
              OutlinedButton(onPressed: c.quit, child: const Text(GameTexts.quit)),
            ]),
          ),
        ),
      ),
    );
  }
}
