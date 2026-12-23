# AR WAR

Jeu de tir en réalité augmentée pour Android (Flutter). La caméra est le décor : on tient l'arme en main, on bouge pour de vrai, on vise des drones virtuels ou de vraies personnes.

## Modes

| Mode | Téléphones | Principe |
|---|---|---|
| Survie | 1 | vagues de drones dans la pièce |
| Cible libre | 1 | on vise de vraies personnes, chacune a une vie virtuelle (3 minutes) |
| Duel réel | 2 à 8, même Wi-Fi | chacun pour soi ou équipes, sans serveur ni compte |

## Code

```
lib/features/game/engine/       moteur pur Dart : armes, dégâts, drones, vagues (testé sans téléphone)
lib/features/game/services/     caméra + détection du corps (ML Kit), capteurs, sons, images
                                visual_tracking.dart : gyroscope visuel et suivi des murs touchés, impacts posés dessus (téléphones sans gyroscope compris)
lib/features/game/widgets/      peintres du monde et de l'arme, affichage tête haute
lib/features/multiplayer/net/   réseau local : TCP 47811, annonce UDP 47810, l'hôte arbitre
android/.../MainActivity.kt     orientation du téléphone, vibrations, écran allumé
tool/assets_src/                sources des images (Blender) et des sons (numpy)
```

L'équilibrage des armes se règle dans `engine/weapon_spec.dart`, celui des vagues dans `GameEngine.composition`.

## Refaire les images et les sons

```
blender -b --python tool/assets_src/render_all.py -- rifle rendu 6
python tool/assets_src/pack.py rendu assets
python tool/assets_src/icon.py rendu/icon.png
```

Travaux disponibles pour Blender : `pistol rifle sniper drones side props hero room`. Aucun modèle, son ou texture ne vient de l'extérieur.

## Tester et compiler

```
flutter test
flutter build apk --release --target-platform android-arm,android-arm64
```

`test/game/` lance de vraies parties dans l'interface et écrit des captures dans `build/shots/`.
L'APK est signé avec la clé de debug : installable directement, mais il faut une vraie clé pour le Play Store.

---

# Base : Flutter Starter Kit

Point de départ propre pour une app Flutter : **GetX**, **structure par fonctionnalités**, **3 thèmes** (clair, sombre, black), composants d'interface prêts à l'emploi et écrans modèles (splash, onboarding, connexion, inscription, accueil, réglages).

Ce kit est la structure de référence des skills `mobile-designer` et `mobile-designer-v2` : tout nouveau projet part de lui.

## Démarrer un nouveau projet

1. Copier le dossier, renommer le package (`name:` dans `pubspec.yaml`) et remplacer `flutter_starter_kit` dans les imports (`package:flutter_starter_kit/...`).
2. Ouvrir `lib/utils/theme/brand.dart` et remplacer les valeurs marquées `TODO(marque)` : couleur de marque, variante de formes, personnalité du mouvement, police.
3. Mettre à jour `AppTexts.appName` et les textes dans `lib/utils/constants/text_strings.dart`.
4. `flutter pub get`, puis `flutter analyze` et `flutter test`.
5. Garder les écrans modèles qui servent, supprimer les autres (et leur entrée dans `routes/app_pages.dart`).

## Structure de `lib/`

```
lib/
├── main.dart                 Initialisation (stockage, bords à bords, réglages) puis runApp
├── app.dart                  GetMaterialApp : thèmes, routes, transitions natives
├── bindings/                 Dépendances GLOBALES (réseau). Les contrôleurs d'écran sont liés dans routes/
├── routes/
│   ├── app_routes.dart       Une constante par écran navigable
│   └── app_pages.dart        Table des routes : écran + contrôleur
├── features/                 UNE fonctionnalité = UN dossier
│   └── <feature>/
│       ├── controllers/      Logique et état (GetxController)
│       ├── models/           Modèles utilisés par cette seule fonctionnalité
│       ├── screens/          Écrans
│       └── widgets/          Widgets propres à cette fonctionnalité
├── data/                     Accès aux données, partagé entre fonctionnalités
│   ├── models/               Modèles partagés (UserModel…)
│   ├── repositories/         Un repository par domaine ; seul à parler à l'API ou au stockage
│   └── services/             Services techniques (notifications, localisation…)
├── common/
│   └── widgets/              Composants réutilisables par TOUTES les fonctionnalités
└── utils/                    Outils sans écran
    ├── constants/            Textes, clés de stockage, chemins d'images, API, tailles fixes, enums
    ├── theme/                brand.dart, design_tokens.dart, motion_personality.dart, app_themes.dart
    ├── device/               Appareil, vibrations (haptics.dart)
    ├── exceptions/ formatters/ helpers/ http/ local_storage/ logging/ popups/ validators/
assets/                       icons/ · images/ · logos/ · animations/ (déclarés dans pubspec.yaml)
test/                         Même arborescence que lib/
```

### Où mettre quoi

| Je crée… | Je le mets dans… |
|---|---|
| un écran | `features/<feature>/screens/` |
| la logique d'un écran | `features/<feature>/controllers/` |
| un widget utilisé par un seul écran ou une seule fonctionnalité | `features/<feature>/widgets/` |
| un widget utilisé par plusieurs fonctionnalités | `common/widgets/` |
| un appel API ou une lecture de stockage | `data/repositories/` (jamais dans un écran) |
| un modèle utilisé par plusieurs fonctionnalités | `data/models/` |
| un texte affiché | `utils/constants/text_strings.dart` |
| une clé de stockage local | `utils/constants/storage_keys.dart` |
| une couleur, un rayon, une durée | nulle part dans un écran : tout vient du thème |

## Nouvelle fonctionnalité en 4 étapes

1. Créer `lib/features/<feature>/{controllers,screens}/` (et `models/`, `widgets/` si besoin).
2. Écrire le contrôleur (`XxxController extends GetxController`) et l'écran (`XxxScreen extends GetView<XxxController>`).
3. Ajouter `static const xxx = '/xxx';` dans `routes/app_routes.dart`.
4. Ajouter le `GetPage` dans `routes/app_pages.dart` avec `binding: BindingsBuilder.put(() => XxxController())`.

## Conventions

- **Fichiers** : `snake_case.dart`, suffixe selon le rôle (`_controller`, `_screen`, `_repository`, `_model`).
- **Classes** : `PascalCase`. Préfixe `App` pour ce qui est global (`AppTexts`, `AppLoaders`, `AppHttpClient`).
- **Imports** : toujours `package:flutter_starter_kit/...`, jamais de chemin relatif.
- **Un écran ne contient pas de logique métier** : elle va dans le contrôleur ; l'accès aux données dans le repository.
- **Réactif** : `.obs` dans le contrôleur, `Obx(() => …)` au plus près du widget qui change.

## Règles d'interface (appliquées par les skills)

- Icônes : **Iconsax uniquement** (`IconsaxPlusLinear.xxx`, `IconsaxPlusBold.xxx` pour l'état sélectionné). Retour = `AppBackButton` (`arrow_left_1`).
- **Aucune ombre** : pas de `BoxShadow`, pas d'`elevation` > 0. On sépare par la surface (`AppSurface`), une bordure de 1 px ou l'espace.
- **Aucune couleur dans un écran** : `context.scheme.xxx` et `context.colors.xxx`. Rayons : `context.shape.component / card / sheet`. Espacement : `context.gap(16)`.
- **Trois thèmes** : clair, sombre, black. Choix dans les réglages, enregistré localement.
- Chargements : `LoadingSwitcher` + skeleton, jamais un spinner plein écran pour afficher des données.
- Vibrations : `Haptics.select / light / success / error`, dans le gestionnaire du geste, jamais dans `build`.

## Composants fournis (`lib/common/widgets/`)

| Fichier | Contenu |
|---|---|
| `adaptive_platform.dart` | `AppBackButton`, `confirmDialog`, `pickDate`, transitions natives, bords à bords |
| `forms.dart` | `AppTextField` + `FieldKind` (clavier, autofill), `PasswordChecklist`, `SignUpForm` |
| `hook_text.dart` | `HookTitle`, `Reveal`, `HeroIntro` (titre mot par mot, accroche, bouton en dernier) |
| `loaders.dart` | `LoadingSwitcher`, `SkeletonRows`, `EqualizerLoader`, `TypingDots`, `BreathingCircle`, `RingProgress` |
| `hero.dart` | `AppHero`, `AfterHero` (transitions liste → détail) |
| `responsive.dart` | `AdaptiveShell` (barre → rail), `ListDetail`, `ContentColumn`, `adaptiveGrid` |
| `illustrations.dart` | `ThemedLottie`, `BulkIcon`, `DrawCheck`, `EmptyState` |

## Tests

- `test/design_tokens_test.dart` : contrastes WCAG des 3 thèmes, zéro élévation, retour `arrow_left_1`.
- `test/app_themes_test.dart` : les thèmes réels de l'app.
- `test/screen_matrix_test.dart` : captures d'écran dans les 3 thèmes et plusieurs tailles (`flutter test --update-goldens test/screen_matrix_test.dart`, puis regarder les images).

## Licence

MIT, voir `LICENSE.md`.
