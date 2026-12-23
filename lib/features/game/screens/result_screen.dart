import 'dart:async';

import 'package:ar_war/data/models/player_profile.dart';
import 'package:ar_war/features/game/controllers/match_result.dart';
import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/game/widgets/game_hud.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.result});
  final MatchResult result;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  MatchResult get r => widget.result;

  @override
  void initState() {
    super.initState();
    SoundBoard.instance.play(r.won || r.mode != GameMode.duel ? Sfx.victory : Sfx.defeat, gain: .8);
  }

  String get _title => switch (r.mode) {
        GameMode.duel => r.won ? 'VICTOIRE' : 'DÉFAITE',
        GameMode.survival => r.record ? 'NOUVEAU RECORD' : 'VAGUE ${r.wave}',
        GameMode.training => '${r.kills} ÉLIMINATION${r.kills > 1 ? 'S' : ''}',
      };

  void _menu() {
    unawaited(r.session?.close());
    Get.offAllNamed<void>(AppRoutes.lobby);
  }

  void _again() {
    if (r.session != null) {
      Get.offNamed<void>(AppRoutes.room, arguments: r.session);
    } else {
      Get.offNamed<void>(AppRoutes.game, arguments: MatchSetup(mode: r.mode, weapon: r.weapon));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    final before = PlayerProfile(xp: r.xpBefore), after = PlayerProfile(xp: r.xpBefore + r.xpGained);
    final lost = r.mode == GameMode.duel && !r.won;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => _menu(),
      child: Scaffold(
        body: SafeArea(
          minimum: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          child: Row(children: [
            Expanded(
              flex: 5,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(_title, style: text.displayLarge?.copyWith(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, color: lost ? scheme.onSurfaceVariant : scheme.primary)),
                ),
                const SizedBox(height: 4),
                Text('${modeName(r.mode)}, ${clock(r.seconds)}', style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
                Flexible(child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Image.asset(weaponAsset(r.weapon), height: 110, fit: BoxFit.contain, alignment: Alignment.centerLeft))),
                Row(children: [
                  Text(after.rank, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  Text('niveau ${after.level}', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  const Spacer(),
                  Text('+${r.xpGained} XP', style: text.titleMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: after.level > before.level ? 0 : before.progress, end: after.progress),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 6),
                ),
                if (after.level > before.level)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text('Niveau ${after.level} atteint', style: text.bodyMedium?.copyWith(color: scheme.primary))),
              ]),
            ),
            const SizedBox(width: 36),
            Expanded(
              flex: 4,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: r.ranking.isNotEmpty
                          ? ScoreTable(players: r.ranking, myId: r.session?.myId, teams: r.session?.rules.teams ?? false)
                          : Column(children: [
                              if (r.mode == GameMode.survival) _Line('Score', '${r.score}'),
                              _Line('Éliminations', '${r.kills}'),
                              _Line('Tirs à la tête', '${r.headshots}'),
                              _Line('Précision', '${(r.accuracy * 100).round()} %'),
                            ]),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _again, child: Text(r.session == null ? GameTexts.replay : GameTexts.toRoom)),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: _menu, child: const Text(GameTexts.menu)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Expanded(child: Text(label, style: text.titleMedium?.copyWith(color: context.scheme.onSurfaceVariant))),
        Text(value, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
    );
  }
}
