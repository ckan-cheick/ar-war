import 'package:ar_war/features/game/controllers/game_controller.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/engine/streak.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/widgets/vision.dart';
import 'package:ar_war/features/multiplayer/net/net_session.dart';
import 'package:ar_war/utils/device/haptics.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

const _number = TextStyle(color: GameColors.hud, fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, fontFeatures: [FontFeature.tabularFigures()], height: 1);

String clock(double s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s.floor() % 60).toString().padLeft(2, '0')}';

/// Affichage tête haute : informations sur les bords, centre libre, pouces sur FEU et VISER.
class GameHud extends StatelessWidget {
  const GameHud({super.key, required this.controller, required this.onPause});
  final GameController controller;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        child: ListenableBuilder(
          listenable: controller.hud,
          builder: (context, _) {
            final g = controller.engine;
            return SafeArea(
              minimum: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Stack(children: [
                Align(alignment: Alignment.topLeft, child: _TopLeft(controller, onPause)),
                Padding(
                  padding: const EdgeInsets.only(left: 14, top: 44),
                  child: ValueListenableBuilder(
                    valueListenable: controller.perf,
                    builder: (_, text, _) => Text(text, style: const TextStyle(color: GameColors.hudDim, fontSize: 10, height: 1, fontFeatures: [FontFeature.tabularFigures()])),
                  ),
                ),
                Align(alignment: Alignment.topRight, child: _Score(controller)),
                Align(alignment: Alignment.topCenter, child: _Notice(g.notice)),
                // Écran brouillé : plus de santé ni de munitions, mais les boutons répondent toujours.
                if (g.jammed <= 0) ...[
                  Align(alignment: const Alignment(-1, -.28), child: _Health(g)),
                  Align(alignment: const Alignment(1, -.28), child: _Ammo(g)),
                ],
                if (g.floater != null) Align(alignment: const Alignment(.12, -.16), child: _Damage(g.floater!)),
                if (g.mode != GameMode.survival && g.jammed <= 0) Align(alignment: const Alignment(0, -.62), child: _TargetBar(controller)),
                if (g.alive) ...[
                  // Clés fixes : l'apparition d'un nombre de dégâts ne doit pas recréer les boutons sous les doigts.
                  Align(key: const ValueKey('gauche'), alignment: Alignment.bottomLeft, child: _LeftThumb(controller)),
                  Align(key: const ValueKey('droite'), alignment: Alignment.bottomRight, child: _RightThumb(controller)),
                ] else
                  Center(child: _Down(controller)),
              ]),
            );
          },
        ),
      );
}

class _TopLeft extends StatelessWidget {
  const _TopLeft(this.c, this.onPause);
  final GameController c;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final g = c.engine;
    final t = c.session?.timeLeft ?? (g.duration > 0 ? g.timeLeft : g.time);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        button: true,
        label: 'Pause',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPause,
          child: const SizedBox.square(dimension: 48, child: Center(child: Icon(IconsaxPlusBold.pause_circle, color: GameColors.hud, size: 28))),
        ),
      ),
      Semantics(
        button: true,
        label: 'Changer de vision',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: c.nextVision,
          child: SizedBox.square(
            dimension: 48,
            child: Center(child: Icon(c.vision.value == Vision.normal ? IconsaxPlusLinear.eye : IconsaxPlusBold.eye, color: c.vision.value == Vision.normal ? GameColors.hud : GameColors.accent, size: 26)),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Text(clock(t), style: _number.copyWith(fontSize: 18, color: (g.duration > 0 || c.session != null) && t < 30 ? GameColors.danger : GameColors.hud)),
      if (g.mode == GameMode.survival && g.wave > 0) ...[
        const SizedBox(width: 14),
        Text('VAGUE ${g.wave}', style: _number.copyWith(fontSize: 16, color: GameColors.accent)),
      ],
    ]);
  }
}

class _Score extends StatelessWidget {
  const _Score(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final s = c.session, g = c.engine;
    final (reward, left) = StreakKind.next(s?.me?.streak ?? 0);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      SizedBox(
        height: 48,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (s != null) ...[
            Text('${reward.label} DANS $left', style: _number.copyWith(fontSize: 12, color: left == 1 ? GameColors.accent : GameColors.hudDim)),
            const SizedBox(width: 14),
          ],
          s == null
              ? Text(g.mode == GameMode.survival ? '${g.score} PTS' : '${g.kills} ÉLIM.', style: _number.copyWith(fontSize: 20))
              : s.rules.teams
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${s.teamScore(s.me?.team ?? 0)}', style: _number.copyWith(fontSize: 22, color: GameColors.ally)),
                      Text('  :  ', style: _number.copyWith(fontSize: 16, color: GameColors.hudDim)),
                      Text('${s.teamScore(1 - (s.me?.team ?? 0))}', style: _number.copyWith(fontSize: 22, color: GameColors.enemy)),
                    ])
                  : Text(s.rules.scoreLimit > 0 ? '${s.me?.kills ?? 0} / ${s.rules.scoreLimit}' : '${s.me?.kills ?? 0}', style: _number.copyWith(fontSize: 20)),
        ]),
      ),
      for (final f in c.feed.where((f) => g.time - f.at < 5))
        Padding(
          // À gauche du compteur de balles, qui doit rester lisible.
          padding: const EdgeInsets.only(bottom: 3, right: 84),
          child: _Plate(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: f.killer, style: TextStyle(color: f.mine ? GameColors.accent : GameColors.hud)),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: Icon(f.head ? IconsaxPlusBold.gps : IconsaxPlusLinear.arrow_right_3, size: 13, color: GameColors.hudDim)),
              ),
              TextSpan(text: f.victim, style: const TextStyle(color: GameColors.hud)),
            ]), style: _number.copyWith(fontSize: 12)),
          ),
        ),
    ]);
  }
}

class _Plate extends StatelessWidget {
  const _Plate({super.key, required this.child, this.mark});
  final Widget child;
  final Color? mark;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: GameColors.plate, border: mark == null ? null : Border(left: BorderSide(color: mark!, width: 3))),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: child),
      );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: text == null ? const SizedBox.shrink() : _Plate(key: ValueKey(text), mark: GameColors.accent, child: Text(text!, style: _number.copyWith(fontSize: 14, letterSpacing: .4))),
        ),
      );
}

class _Health extends StatelessWidget {
  const _Health(this.g);
  final GameEngine g;

  @override
  Widget build(BuildContext context) {
    final r = (g.hp / GameEngine.maxHp).clamp(0.0, 1.0);
    final color = r < .3 ? GameColors.danger : r < 1 && g.sinceHurt > GameEngine.regenDelay ? GameColors.heal : GameColors.hud;
    return Semantics(
      label: 'Santé ${g.hp.ceil()} sur 500${g.armor > 0 ? ', gilet ${g.armor.ceil()}' : ''}',
      excludeSemantics: true,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${g.hp.ceil()}', style: _number.copyWith(fontSize: 20, color: color)),
        const SizedBox(height: 6),
        Row(mainAxisSize: MainAxisSize.min, children: [
          _Gauge(r, color),
          if (g.armor > 0) Padding(padding: const EdgeInsets.only(left: 5), child: _Gauge(g.armor / GameEngine.maxArmor, GameColors.ally)),
        ]),
      ]),
    );
  }
}

/// Jauge verticale : santé ou gilet.
class _Gauge extends StatelessWidget {
  const _Gauge(this.ratio, this.color);
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 6,
        height: 104,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: GameColors.hudFaint),
          child: Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: ratio.clamp(0, 1), child: ColoredBox(color: color, child: const SizedBox.expand()))),
        ),
      );
}

class _Ammo extends StatelessWidget {
  const _Ammo(this.g);
  final GameEngine g;

  @override
  Widget build(BuildContext context) {
    final a = g.ammo, max = g.spec.magazine, low = a.mag <= max * .25;
    final color = a.mag == 0 ? GameColors.danger : low ? GameColors.low : GameColors.hud;
    return Semantics(
      label: '${a.mag} balles, ${a.spare} chargeurs',
      excludeSemantics: true,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('${a.mag}', style: _number.copyWith(fontSize: 28, color: color)),
          Text(' /$max', style: _number.copyWith(fontSize: 13, color: GameColors.hudDim)),
        ]),
        const SizedBox(height: 6),
        SizedBox(width: 12, height: 104, child: CustomPaint(painter: _Rounds(a.mag, max, color))),
        const SizedBox(height: 6),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < a.spare; i++) const Padding(padding: EdgeInsets.only(left: 3), child: SizedBox(width: 5, height: 12, child: ColoredBox(color: GameColors.hud))),
          if (a.spare == 0) Text('0 CHARGEUR', style: _number.copyWith(fontSize: 11, color: GameColors.danger)),
        ]),
        if (g.piercing > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('PERFORANTES ${g.piercing}', style: _number.copyWith(fontSize: 12, color: GameColors.low))),
      ]),
    );
  }
}

class _Rounds extends CustomPainter {
  const _Rounds(this.left, this.max, this.color);
  final int left, max;
  final Color color;

  @override
  void paint(Canvas c, Size s) {
    final step = s.height / max, full = Paint()..color = color, empty = Paint()..color = GameColors.hudFaint;
    for (var i = 0; i < max; i++) {
      c.drawRect(Rect.fromLTWH(0, s.height - (i + 1) * step, s.width, step * .68), i < left ? full : empty);
    }
  }

  @override
  bool shouldRepaint(_Rounds old) => old.left != left || old.color != color || old.max != max;
}

class _Damage extends StatelessWidget {
  const _Damage(this.f);
  final Floater f;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(f.value),
        tween: Tween(begin: 1.45, end: 1),
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        builder: (_, k, child) => Transform.scale(scale: k, child: child),
        child: Text('${f.value.round()}', style: _number.copyWith(fontSize: 30, color: f.critical ? GameColors.critical : GameColors.hud)),
      );
}

/// Santé de la personne visée.
class _TargetBar extends StatelessWidget {
  const _TargetBar(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final g = c.engine;
    if (!g.locked) return const SizedBox.shrink();
    final p = c.aimedPlayer;
    if (c.session != null && p == null) return const SizedBox.shrink();
    final name = p?.name.toUpperCase() ?? 'CIBLE', r = p == null ? g.bodyRatio : (p.hp / GameEngine.maxHp).clamp(0.0, 1.0);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(name, style: _number.copyWith(fontSize: 14, color: GameColors.enemy)),
      const SizedBox(height: 4),
      SizedBox(
        width: 130,
        height: 5,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: GameColors.shade),
          child: Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: r, child: const ColoredBox(color: GameColors.enemy, child: SizedBox.expand()))),
        ),
      ),
    ]);
  }
}

class _Down extends StatelessWidget {
  const _Down(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text('ÉLIMINÉ', style: _number.copyWith(fontSize: 52, color: GameColors.hud, letterSpacing: 1)),
        if (c.killedBy != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('par ${c.killedBy}', style: _number.copyWith(fontSize: 18, color: GameColors.hudDim))),
        const SizedBox(height: 14),
        Text('Retour au combat dans ${c.engine.respawnIn?.ceil() ?? 0}', style: _number.copyWith(fontSize: 18)),
      ]);
}

/// Bouton de jeu : réagit au contact (pas au relâchement) et accepte plusieurs doigts à la fois.
class _Pad extends StatefulWidget {
  const _Pad({required this.size, required this.label, required this.onDown, this.onUp, this.icon, this.text, this.active = false, this.enabled = true, this.badge, this.fillOnPress = false, this.onDrag});
  final double size;
  final String label;
  final IconData? icon;
  final Widget? text;
  final VoidCallback onDown;
  final VoidCallback? onUp;
  final void Function(Offset delta)? onDrag;
  final bool active, enabled, fillOnPress;
  final int? badge;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  bool _down = false;

  void _release() {
    if (!_down || !mounted) return;
    setState(() => _down = false);
    widget.onUp?.call();
  }

  @override
  void dispose() {
    if (_down) widget.onUp?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = _down || widget.active;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          if (!widget.enabled) return;
          setState(() => _down = true);
          widget.onDown();
        },
        onPointerMove: (e) => widget.onDrag?.call(e.delta),
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: Opacity(
          opacity: widget.enabled ? 1 : .35,
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _down && widget.fillOnPress ? GameColors.hudDim : on ? GameColors.hudFaint : GameColors.shade.withValues(alpha: .18),
                    border: Border.all(color: widget.active ? GameColors.accent : GameColors.hud, width: 2),
                  ),
                  child: Center(child: widget.text ?? Icon(widget.icon, color: GameColors.hud, size: widget.size * .42)),
                ),
              ),
              if (widget.badge != null)
                Positioned(
                  right: -4,
                  top: -4,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: GameColors.hud, shape: BoxShape.circle),
                    child: SizedBox.square(dimension: 20, child: Center(child: Text('${widget.badge}', style: _number.copyWith(fontSize: 12, color: GameColors.ink)))),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

Widget _word(String t, double s) => Text(t, style: _number.copyWith(fontSize: s, letterSpacing: .5));

class _LeftThumb extends StatelessWidget {
  const _LeftThumb(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final g = c.engine;
    void act(VoidCallback f) {
      Haptics.select();
      f();
      c.hud.value++;
    }

    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      _Pad(size: 78, label: 'Viser', text: _word('VISER', 15), active: g.aiming, enabled: g.reload == null, onDown: () => act(g.toggleAim)),
      const SizedBox(width: 14),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          button: true,
          label: 'Changer de grenade, ${g.grenade.label.toLowerCase()}',
          excludeSemantics: true,
          onTap: () => act(g.nextGrenade),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => act(g.nextGrenade),
            child: SizedBox(
              width: 84,
              height: 48,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(IconsaxPlusLinear.arrow_swap_horizontal, size: 18, color: GameColors.hud),
                const SizedBox(height: 3),
                Text(g.grenade.label, style: _number.copyWith(fontSize: 11)),
              ]),
            ),
          ),
        ),
        _Pad(
          size: 58,
          label: 'Grenade ${g.grenade.label.toLowerCase()}',
          enabled: g.grenadesLeft > 0,
          badge: g.stock[g.grenade],
          onDown: () => act(g.throwGrenade),
          text: Image.asset('assets/props/${switch (g.grenade) { GrenadeKind.frag => 'grenade', GrenadeKind.flash => 'flash', GrenadeKind.smoke => 'smoke' }}.webp', width: 36, height: 36, fit: BoxFit.contain),
        ),
      ]),
    ]);
  }
}

class _RightThumb extends StatelessWidget {
  const _RightThumb(this.c);
  final GameController c;

  @override
  Widget build(BuildContext context) {
    final g = c.engine;
    final other = g.weapons.length > 1 ? g.weapons[(g.current + 1) % g.weapons.length].id : null;
    // Lu ici : le doigt peut encore glisser juste après la disparition du bouton.
    final height = MediaQuery.sizeOf(context).height;
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (other != null) ...[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.select();
              g.nextWeapon();
            },
            child: Semantics(
              button: true,
              label: 'Changer d\'arme',
              child: SizedBox(width: 92, height: 48, child: Padding(padding: const EdgeInsets.all(5), child: Image.asset('assets/weapons/side_${other.name}.webp', fit: BoxFit.contain))),
            ),
          ),
          const SizedBox(height: 10),
        ],
        _Pad(size: 58, label: 'Recharger', icon: IconsaxPlusLinear.refresh, active: g.reload != null, enabled: g.ammo.mag < g.spec.magazine, onDown: () {
          Haptics.select();
          g.startReload();
        }),
      ]),
      const SizedBox(width: 16),
      // Le pouce peut glisser sur FEU pour corriger la visée sans lâcher la détente.
      _Pad(
        size: 104,
        label: 'Tirer',
        fillOnPress: true,
        text: _word('FEU', 22),
        onDown: () => g.setTrigger(true),
        onUp: () => g.setTrigger(false),
        onDrag: (d) => c.drag(d, height),
      ),
    ]);
  }
}

/// Classement final ou en pause d'une partie à plusieurs.
class ScoreTable extends StatelessWidget {
  const ScoreTable({super.key, required this.players, this.myId, this.teams = false});
  final List<NetPlayer> players;
  final String? myId;
  final bool teams;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, p) in players.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 26, child: Text('${i + 1}', style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant))),
            Expanded(child: Text(p.name, overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(color: p.id == myId ? scheme.primary : scheme.onSurface, fontWeight: FontWeight.w700))),
            if (teams) Text(p.team == 0 ? 'Bleu' : 'Rouge', style: text.bodySmall),
            SizedBox(width: 92, child: Text('${p.kills} élim.  ${p.deaths} mort${p.deaths > 1 ? 's' : ''}', textAlign: TextAlign.end, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant))),
          ]),
        ),
    ]);
  }
}

String modeName(GameMode m) => switch (m) { GameMode.survival => 'Survie', GameMode.training => 'Cible libre', GameMode.duel => 'Duel réel' };
String weaponAsset(WeaponId w) => 'assets/weapons/side_${w.name}.webp';
