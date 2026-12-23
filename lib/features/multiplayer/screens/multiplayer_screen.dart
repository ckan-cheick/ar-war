import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/features/multiplayer/controllers/multiplayer_controller.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class MultiplayerScreen extends GetView<MultiplayerController> {
  const MultiplayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 10, 24, 12),
        child: Column(children: [
          Row(children: [const AppBackButton(), const SizedBox(width: 4), Text(GameTexts.duelTitle, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700))]),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      TextField(
                        controller: controller.name,
                        maxLength: 14,
                        keyboardType: TextInputType.name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(labelText: GameTexts.yourName, counterText: ''),
                      ),
                      const SizedBox(height: 18),
                      Obx(() => FilledButton(onPressed: controller.busy.value ? null : controller.create, child: const Text(GameTexts.create))),
                      const SizedBox(height: 8),
                      Text(GameTexts.createHook, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      Obx(() => controller.error.value == null ? const SizedBox.shrink() : Semantics(liveRegion: true, child: Text(controller.error.value!, style: text.bodyMedium?.copyWith(color: scheme.error)))),
                    ]),
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: TextField(
                            controller: controller.code,
                            maxLength: 8,
                            keyboardType: TextInputType.visiblePassword, // clavier avec chiffres, sans suggestions
                            autocorrect: false,
                            enableSuggestions: false,
                            textCapitalization: TextCapitalization.characters,
                            textInputAction: TextInputAction.go,
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]'))],
                            onSubmitted: (_) => controller.joinCode(),
                            decoration: const InputDecoration(labelText: GameTexts.codeLabel, counterText: ''),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(width: 124, height: 56, child: Obx(() => OutlinedButton(onPressed: controller.busy.value ? null : controller.joinCode, child: const Text(GameTexts.join)))),
                      ]),
                      const SizedBox(height: 16),
                      ValueListenableBuilder(
                        valueListenable: controller.finder.rooms,
                        builder: (context, rooms, _) => rooms.isEmpty
                            ? Row(children: [
                                const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                const SizedBox(width: 12),
                                Expanded(child: Text(GameTexts.searching, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant))),
                              ])
                            : Column(children: [
                                for (final r in rooms)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: AppSurface(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      onTap: r.open ? () => controller.joinRoom(r) : null,
                                      child: Row(children: [
                                        Expanded(child: Text('Partie de ${r.name}', overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                                        Text(r.open ? '${r.players} joueur${r.players > 1 ? 's' : ''}' : 'en cours', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                                      ]),
                                    ),
                                  ),
                              ]),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
