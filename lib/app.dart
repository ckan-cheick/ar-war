import 'package:flutter/material.dart';
import 'package:ar_war/features/settings/controllers/settings_controller.dart';
import 'package:ar_war/routes/app_pages.dart';
import 'package:ar_war/routes/app_routes.dart';
import 'package:ar_war/utils/constants/text_strings.dart';
import 'package:get/get.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsController.instance;
    // Obx : changer de thème dans les réglages reconstruit l'application avec les nouveaux thèmes.
    return Obx(
      () => GetMaterialApp(
        title: AppTexts.appName,
        theme: settings.lightTheme,
        darkTheme: settings.darkTheme,
        themeMode: settings.themeMode,
        defaultTransition: Transition.native,
        initialRoute: AppRoutes.splash,
        getPages: AppPages.pages,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
