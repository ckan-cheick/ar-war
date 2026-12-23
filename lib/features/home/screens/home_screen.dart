import 'package:flutter/material.dart';
import 'package:ar_war/common/widgets/responsive.dart';
import 'package:ar_war/features/home/controllers/home_controller.dart';
import 'package:ar_war/features/home/screens/home_tab.dart';
import 'package:ar_war/features/settings/screens/settings_screen.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:get/get.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

/// Coque de navigation : barre du bas sur téléphone, rail sur tablette (AdaptiveShell).
class HomeScreen extends GetView<HomeController> {
  const HomeScreen({super.key});

  static const List<AppDestination> _destinations = [
    AppDestination(IconsaxPlusLinear.home_2, IconsaxPlusBold.home_2, AppTexts.homeTitle),
    AppDestination(IconsaxPlusLinear.setting_2, IconsaxPlusBold.setting_2, AppTexts.settingsTitle),
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => AdaptiveShell(
        index: controller.tab.value,
        onSelect: controller.selectTab,
        destinations: _destinations,
        body: IndexedStack(
          index: controller.tab.value,
          children: const [HomeTab(), SettingsScreen()],
        ),
      ),
    );
  }
}
