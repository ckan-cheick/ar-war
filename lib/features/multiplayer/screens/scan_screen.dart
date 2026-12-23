import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:ar_war/features/game/widgets/camera_view.dart';
import 'package:ar_war/features/multiplayer/controllers/scan_controller.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:ar_war/utils/theme/game_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

class ScanScreen extends GetView<ScanController> {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme, scheme = context.scheme;
    return Scaffold(
      body: Row(children: [
        SizedBox(
          width: 280,
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(12, 10, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const AppBackButton(), Expanded(child: Text(GameTexts.scan, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)))]),
              Padding(padding: const EdgeInsets.fromLTRB(12, 6, 0, 10), child: Text(GameTexts.scanHow, style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant))),
              Expanded(
                child: Obx(() {
                  controller.revision.value;
                  final chosen = controller.target.value;
                  return ListView(children: [
                    for (final p in controller.others)
                      ListTile(
                        selected: p.id == chosen,
                        title: Text(p.name, overflow: TextOverflow.ellipsis),
                        trailing: p.signature == null ? null : Icon(IconsaxPlusBold.tick_circle, color: scheme.primary, semanticLabel: 'Tenue scannée'),
                        onTap: () => controller.pick(p.id),
                      ),
                  ]);
                }),
              ),
            ]),
          ),
        ),
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            const ColoredBox(color: GameColors.ink),
            CameraView(camera: controller.camera),
            ValueListenableBuilder(
              valueListenable: controller.camera.state,
              builder: (_, state, _) => state == CameraState.denied || state == CameraState.unavailable
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Caméra indisponible. Autorise-la dans les réglages du téléphone.', textAlign: TextAlign.center, style: text.titleMedium)))
                  : const SizedBox.shrink(),
            ),
            ValueListenableBuilder(
              valueListenable: controller.camera.state,
              builder: (_, state, frame) => state == CameraState.live ? frame! : const SizedBox.shrink(),
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: .34,
                  heightFactor: .84,
                  child: Obx(() => DecoratedBox(decoration: BoxDecoration(border: Border.all(color: controller.progress.value >= 1 ? scheme.primary : GameColors.hud, width: 2)))),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Obx(() => LinearProgressIndicator(value: controller.progress.value.clamp(0, 1), minHeight: 6)),
            ),
          ]),
        ),
      ]),
    );
  }
}
