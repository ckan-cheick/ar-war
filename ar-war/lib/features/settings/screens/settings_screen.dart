import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/adaptive_platform.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/settings/controllers/settings_controller.dart';
import 'package:ar_war/utils/constants/enums.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:ar_war/utils/theme/design_tokens.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Onglet « Réglages » de l'accueil (pas de bouton retour : c'est un onglet, pas une page empilée).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  String _label(AppThemeChoice c) => switch (c) {
        AppThemeChoice.system => AppTexts.themeSystem,
        AppThemeChoice.clair => AppTexts.themeLight,
        AppThemeChoice.sombre => AppTexts.themeDark,
        AppThemeChoice.black => AppTexts.themeBlack,
      };

  Future<void> _confirmLogout(BuildContext context, SettingsController controller) async {
    final ok = await confirmDialog(
      context,
      title: AppTexts.logoutConfirmTitle,
      message: AppTexts.logoutConfirmMessage,
      confirm: AppTexts.logout,
      destructive: true,
    );
    if (ok == true) await controller.logout();
  }

  @override
  Widget build(BuildContext context) {
    final controller = SettingsController.instance;
    final scheme = context.scheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(AppTexts.settingsTitle)),
      body: ContentColumn(
        child: ListView(
          padding: EdgeInsets.symmetric(vertical: context.gap(8)),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(context.gap(16), context.gap(8), context.gap(16), context.gap(4)),
              child: Text(AppTexts.themeSection, style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            Obx(
              () => Column(
                children: [
                  for (final choice in AppThemeChoice.values)
                    ListTile(
                      title: Text(_label(choice)),
                      trailing: controller.themeChoice.value == choice ? Icon(IconsaxPlusBold.tick_circle, color: scheme.primary) : null,
                      onTap: () => controller.setTheme(choice),
                    ),
                ],
              ),
            ),
            const Divider(),
            Obx(
              () => SwitchListTile.adaptive(
                title: const Text(AppTexts.hapticsLabel),
                secondary: const Icon(IconsaxPlusLinear.mobile),
                value: controller.hapticsEnabled.value,
                onChanged: controller.setHaptics,
              ),
            ),
            const Divider(),
            ListTile(
              leading: Icon(IconsaxPlusLinear.logout, color: scheme.error),
              title: Text(AppTexts.logout, style: TextStyle(color: scheme.error)),
              onTap: () => _confirmLogout(context, controller),
            ),
          ],
        ),
      ),
    );
  }
}
