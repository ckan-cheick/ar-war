import 'package:ar_war/app.dart';
import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/settings/controllers/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  // Jeu en paysage, plein écran : les barres système reviennent en glissant depuis un bord.
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // Les réglages (thème, vibrations) doivent exister AVANT le premier build de l'application.
  Get
    ..put(SettingsController(), permanent: true)
    ..put(ProfileRepository(), permanent: true);
  runApp(const App());
}
