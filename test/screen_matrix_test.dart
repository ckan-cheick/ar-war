// mobile-designer · screen_matrix_test.dart
// Matrice de captures « voir l'écran avant de le livrer » (skill mobile-designer). Voir references/verification-visuelle.md.
//
//   1. Copier ce fichier dans test/ de l'app et adapter la section « À ADAPTER ».
//   2. Générer :      flutter test --update-goldens test/screen_matrix_test.dart
//   3. Ouvrir les PNG dans test/goldens/<écran>/ et les regarder (c'est le but).
//   4. Ensuite :      flutter test test/screen_matrix_test.dart   → compare et signale toute régression visuelle.
//
// Un débordement (RenderFlex overflowed) ou toute autre exception fait échouer le test : c'est voulu.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// import 'package:mon_app/features/home/home_page.dart'; // ⬅ À ADAPTER : l'écran à vérifier
// Les VRAIS thèmes de l'app : `appThemes()` renvoie {'clair', 'sombre', 'black'} (voir implementation-flutter.md §2).
import 'package:ar_war/utils/theme/app_themes.dart';

// ── À ADAPTER ────────────────────────────────────────────────────────────────
final screens = <String, Widget Function()>{
  // 'accueil': () => const HomePage(), // nom du dossier de captures → constructeur de l'écran
  'exemple': () => const Scaffold(body: Center(child: Text('Remplace-moi par ton écran'))),
};

/// Les trois thèmes RÉELS de l'app (ceux de `MaterialApp`) : aucune couleur, aucune teinte de démonstration dans ce fichier.
/// `appThemes()` est défini dans le projet : tokens du skill (`buildThemes(AppPalette.fromAccent(brandAccent), appVariant)`)
/// ou thèmes déjà existants de l'app (`{'clair': lightTheme, 'sombre': darkTheme, 'black': blackTheme}`).
final themes = appThemes();
// ─────────────────────────────────────────────────────────────────────────────

/// Tailles en dp (largeur × hauteur). Ajoute 'pliable-ouvert': Size(841, 701) si l'app cible les pliables.
const devices = <String, Size>{
  'tel-petit': Size(360, 640),
  'tel': Size(390, 844),
  'tel-paysage': Size(844, 390),
  'tablette': Size(820, 1180),
  'tablette-paysage': Size(1180, 820),
};

const textScales = <double>[1.0, 1.6]; // 1.6 = texte système très agrandi
const pixelRatio = 2.0;

/// Les tests n'ont pas de vraies polices : sans ceci, texte ET icônes s'affichent en rectangles.
/// 1) toutes les polices déclarées par l'app et ses packages (Iconsax, police de marque…) via FontManifest ;
/// 2) Roboto (police par défaut de Material) depuis le SDK Flutter.
Future<void> _loadFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in entry['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final loader = FontLoader('Roboto');
    for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      final file = File('$root/bin/cache/artifacts/material_fonts/$f');
      if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }
}
Future<void> _pump(WidgetTester t, Widget screen, ThemeData theme, Size size, double scale, {double keyboard = 0}) async {
  t.view
    ..devicePixelRatio = pixelRatio
    ..physicalSize = size * pixelRatio
    ..viewInsets = FakeViewPadding(bottom: keyboard * pixelRatio);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
    home: screen,
  ));
  await t.pump(const Duration(milliseconds: 800)); // laisse finir les animations d'entrée
}

void main() {
  setUpAll(_loadFonts);

  for (final MapEntry(key: screen, value: build) in screens.entries) {
    for (final MapEntry(key: themeName, value: theme) in themes.entries) {
      for (final MapEntry(key: deviceName, value: size) in devices.entries) {
        for (final scale in textScales) {
          testWidgets('$screen · $themeName · $deviceName · x$scale', (t) async {
            await _pump(t, build(), theme, size, scale);
            expect(t.takeException(), isNull, reason: 'exception ou débordement (overflow) sur cet écran');
            await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$screen/$themeName-$deviceName-x$scale.png'));
          });
        }
      }
    }

    // Clavier ouvert (formulaires) : le bouton principal et le champ actif restent-ils visibles ?
    testWidgets('$screen · clavier ouvert', (t) async {
      await _pump(t, build(), themes['sombre']!, devices['tel']!, 1.0, keyboard: 300);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$screen/clavier-tel-sombre.png'));
    });

    // Plateforme iOS : mêmes thèmes, mais composants et comportements natifs d'iOS (la plateforme de test par défaut est Android).
    testWidgets('$screen · iOS', (t) async {
      await _pump(t, build(), themes['clair']!.copyWith(platform: TargetPlatform.iOS), devices['tel']!, 1.0);
      expect(t.takeException(), isNull);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$screen/ios-tel-clair.png'));
    });

    // Pellicule du mouvement : l'écran à 0, 120, 240 et 400 ms (pour VOIR l'animation d'entrée).
    testWidgets('$screen · pellicule d\'entrée', (t) async {
      t.view
        ..devicePixelRatio = pixelRatio
        ..physicalSize = devices['tel']! * pixelRatio;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: themes['clair'], home: build()));
      var elapsed = 0;
      for (final ms in [0, 120, 240, 400]) {
        await t.pump(Duration(milliseconds: ms - elapsed));
        elapsed = ms;
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$screen/film-${ms.toString().padLeft(3, '0')}ms.png'));
      }
      await t.pump(const Duration(seconds: 2)); // laisse expirer les minuteries d'animation (sinon : « Timer still pending »)
    });
  }
}
