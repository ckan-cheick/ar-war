import 'package:ar_war/features/game/engine/game_engine.dart';
import 'package:ar_war/features/game/widgets/game_hud.dart';
import 'package:ar_war/features/lobby/controllers/lobby_controller.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Menu principal : un appui sur un mode lance la partie.
class LobbyScreen extends GetView<LobbyController> {
  const LobbyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme, text = Theme.of(context).textTheme;
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        // L'arme occupe la moitié droite : le texte reste sur un fond calme.
        LayoutBuilder(
          builder: (_, box) => Stack(children: [
            Positioned(left: box.maxWidth * .32, top: 0, bottom: 0, width: box.maxWidth * .84, child: Image.asset('assets/images/hero.webp', fit: BoxFit.cover)),
          ]),
        ),
        DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: [scheme.surface, scheme.surface.withValues(alpha: .8), scheme.surface.withValues(alpha: 0)], stops: const [.32, .44, .62])),
        ),
        SafeArea(
          minimum: const EdgeInsets.fromLTRB(28, 14, 20, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              flex: 6,
              child: Center(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(AppTexts.appName, style: text.displayMedium?.copyWith(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic, height: 1)),
                    const SizedBox(height: 4),
                    Text('Version ${AppTexts.version}', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 10),
                    for (final (mode, hook) in const [(GameMode.survival, GameTexts.survivalHook), (GameMode.training, GameTexts.trainingHook), (GameMode.duel, GameTexts.duelHook)])
                      _Mode(mode: mode, hook: hook, onTap: () => controller.play(mode)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 5,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  const Flexible(child: _Rank()),
                  const SizedBox(width: 6),
                  IconButton(tooltip: GameTexts.settings, onPressed: () => Get.toNamed<void>(AppRoutes.gameSettings), icon: const Icon(IconsaxPlusLinear.setting_2)),
                ]),
                const Spacer(),
                const _WeaponChip(),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Mode extends StatelessWidget {
  const _Mode({required this.mode, required this.hook, required this.onTap});
  final GameMode mode;
  final String hook;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(modeName(mode), style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.15)),
              const SizedBox(height: 2),
              Text(hook, style: text.bodyMedium?.copyWith(color: context.scheme.onSurfaceVariant)),
            ]),
          ),
          const SizedBox(width: 12),
          Icon(IconsaxPlusBold.play, color: context.scheme.primary, size: 26),
        ]),
      ),
    );
  }
}

class _Rank extends GetView<LobbyController> {
  const _Rank();

  @override
  Widget build(BuildContext context) => Obx(() {
        final p = controller.repo.profile.value, text = Theme.of(context).textTheme;
        return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text('${p.rank}, niveau ${p.level}', maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
          const SizedBox(height: 4),
          SizedBox(width: 120, child: LinearProgressIndicator(value: p.progress, minHeight: 3)),
        ]);
      });
}

class _WeaponChip extends GetView<LobbyController> {
  const _WeaponChip();

  @override
  Widget build(BuildContext context) => Obx(() {
        final w = controller.repo.profile.value.weapon, text = Theme.of(context).textTheme;
        return AppSurface(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          onTap: () => Get.toNamed<void>(AppRoutes.arsenal),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Image.asset(weaponAsset(w), width: 96, height: 44, fit: BoxFit.contain)),
            const SizedBox(width: 14),
            Flexible(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(w.spec.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(GameTexts.arsenal, style: text.bodySmall?.copyWith(color: context.scheme.primary)),
              ]),
            ),
          ]),
        );
      });
}
