import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/features/arsenal/controllers/arsenal_controller.dart';
import 'package:ar_war/features/game/engine/weapon_spec.dart';
import 'package:ar_war/features/game/widgets/game_hud.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ArsenalScreen extends GetView<ArsenalController> {
  const ArsenalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 10, 24, 16),
        child: Column(children: [
          Row(children: [const AppBackButton(), const SizedBox(width: 4), Text(GameTexts.arsenal, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700))]),
          Expanded(
            child: Obx(() {
              final w = controller.selected.value, s = w.spec, equipped = controller.repo.profile.value.weapon == w;
              return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  width: 150,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(children: [
                        for (final id in WeaponId.values)
                          Semantics(
                            selected: id == w,
                            button: true,
                            child: InkWell(
                              onTap: () => controller.select(id),
                              child: DecoratedBox(
                                decoration: BoxDecoration(border: Border(left: BorderSide(color: id == w ? scheme.primary : scheme.outlineVariant, width: 3))),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                                  child: Opacity(
                                    opacity: id == w ? 1 : .55,
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Image.asset(weaponAsset(id), height: 40, width: 112, fit: BoxFit.contain, alignment: Alignment.centerLeft),
                                      Text(id.spec.category, style: text.bodySmall),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Image.asset(weaponAsset(w), key: ValueKey(w), fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 4,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.label, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            for (final (label, value, shown) in ArsenalController.stats(s)) _Stat(label, value, shown),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(onPressed: equipped ? null : controller.equip, child: Text(equipped ? GameTexts.equipped : GameTexts.equip)),
                  ]),
                ),
              ]);
            }),
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.shown);
  final String label, shown;
  final double value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(label, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant))),
          Text(shown, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 4),
        ),
      ]),
    );
  }
}
