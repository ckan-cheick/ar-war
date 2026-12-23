import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/settings/controllers/settings_controller.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Réglages du jeu, ouverts depuis le menu.
class GameSettingsScreen extends StatefulWidget {
  const GameSettingsScreen({super.key});

  @override
  State<GameSettingsScreen> createState() => _GameSettingsScreenState();
}

class _GameSettingsScreenState extends State<GameSettingsScreen> {
  final _repo = ProfileRepository.instance;
  late final _name = TextEditingController(text: _repo.profile.value.name);

  void _save(String v) {
    final n = v.trim();
    if (n.isNotEmpty) _repo.edit((p) => p.name = n);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsController.instance;
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(), title: const Text(GameTexts.settings)),
      body: SafeArea(
        child: ContentColumn(
          child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: TextField(controller: _name, maxLength: 14, keyboardType: TextInputType.name, onChanged: _save, textInputAction: TextInputAction.done, decoration: const InputDecoration(labelText: GameTexts.yourName, counterText: '')),
            ),
            Obx(() => ListTile(
                  leading: const Icon(IconsaxPlusLinear.volume_high),
                  title: const Text(GameTexts.volume),
                  subtitle: Slider.adaptive(
                    value: _repo.volume.value,
                    label: '${(_repo.volume.value * 100).round()} %',
                    divisions: 10,
                    onChanged: (v) {
                      _repo.setVolume(v);
                      SoundBoard.instance.volume = v;
                    },
                    onChangeEnd: (_) => SoundBoard.instance.play(Sfx.pistol0),
                  ),
                )),
            Obx(() => SwitchListTile.adaptive(
                  secondary: const Icon(IconsaxPlusLinear.mobile),
                  title: const Text(GameTexts.vibration),
                  value: settings.hapticsEnabled.value,
                  onChanged: settings.setHaptics,
                )),
            Obx(() => SwitchListTile.adaptive(
                  secondary: const Icon(IconsaxPlusLinear.gps),
                  title: const Text(GameTexts.aimAssist),
                  subtitle: const Text(GameTexts.aimAssistHook),
                  value: _repo.aimAssist.value,
                  onChanged: _repo.setAimAssist,
                )),
            Obx(() => SwitchListTile.adaptive(
                  secondary: const Icon(IconsaxPlusLinear.camera),
                  title: const Text(GameTexts.sharpCamera),
                  subtitle: const Text(GameTexts.sharpCameraHook),
                  value: _repo.sharpCamera.value,
                  onChanged: _repo.setSharpCamera,
                )),
            ListTile(
              leading: const Icon(IconsaxPlusLinear.shield_tick),
              title: const Text(GameTexts.safetyTitle),
              onTap: () => Get.toNamed<void>(AppRoutes.safety),
            ),
          ]),
        ),
      ),
    );
  }
}
