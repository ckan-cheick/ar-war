import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ar_war/data/repositories/profile_repository.dart';
import 'package:ar_war/features/game/services/sound_board.dart';
import 'package:ar_war/features/settings/controllers/settings_controller.dart';
import 'package:ar_war/routes/app_pages.dart';
import 'package:ar_war/utils/theme/app_themes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Banc d'essai des écrans : vraies polices, vraies images, captures dans build/shots.
final shotKey = GlobalKey();

Future<void> bootServices() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dir = Directory.systemTemp.createTempSync('arwar').path;
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir);
  SoundBoard.instance.silent = true;
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest) {
    final loader = FontLoader(entry['family'] as String);
    for (final f in entry['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
  await GetStorage.init();
}

void resetServices() {
  Get.reset();
  Get
    ..testMode = true
    ..put(SettingsController(), permanent: true)
    ..put(ProfileRepository(), permanent: true);
}

Future<void> openApp(WidgetTester t, String route, {Object? arguments, Size size = const Size(800, 360), double scale = 1}) async {
  t.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(t.view.reset);
  // Un fichier mis en cache par le test précédent resterait bloqué dans son ancienne zone de temps.
  rootBundle.clear();
  resetServices();
  await t.pumpWidget(RepaintBoundary(
    key: shotKey,
    child: GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: appThemes()['black'],
      // Page neutre au départ : sans elle, l'écran de démarrage s'ouvrirait et redirigerait tout seul.
      getPages: [GetPage(name: '/vide', page: () => const Scaffold()), ...AppPages.pages],
      initialRoute: '/vide',
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
    ),
  ));
  await t.pump();
  Get.toNamed<void>(route, arguments: arguments);
  await settle(t);
}

/// Laisse le vrai temps aux décodages d'images, puis avance les animations.
Future<void> settle(WidgetTester t, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> shot(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final b = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final f = File('build/shots/$name.png')..parent.createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}
