# Contribuer à AR War

Merci de ton aide. Tu peux écrire en français ou en anglais (voir aussi [`README.en.md`](README.en.md)). En participant au projet, tu acceptes de respecter notre [code de conduite](CODE_OF_CONDUCT.md).

Pour signaler une faille de sécurité, **n'ouvre pas d'issue publique** : suis la procédure privée décrite dans [`SECURITY.md`](SECURITY.md).

## Signaler un bug ou proposer une idée

Ouvre une [issue](https://github.com/ckan-cheick/ar-war/issues/new/choose) en utilisant le formulaire adapté (bug ou idée). Pour un bug, indique :

- le modèle du téléphone et la version d'Android ;
- la version du jeu, affichée dans le menu ;
- ce que tu faisais, ce qui s'est passé, ce que tu attendais ;
- si possible une vidéo, sans personne qui n'a pas donné son accord.

## Proposer du code

1. Pour un gros changement, ouvre d'abord une issue pour en parler.
2. Crée une copie du dépôt (fork) et une branche.
3. Fais un changement à la fois, avec un test quand c'est possible.
4. Lance les vérifications ci-dessous.
5. Ouvre une pull request qui explique le but du changement et sur quel téléphone tu l'as essayé.

À chaque pull request, GitHub relance tout seul ces vérifications sur le jeu et sur le site, et compile l'APK. Tu peux le télécharger pendant 7 jours depuis la page de la vérification (`ar-war-apk`) ; désinstalle d'abord le jeu du téléphone, car la clé de signature change à chaque fois. Pour ta première contribution, il peut attendre l'accord du mainteneur avant de les lancer.

La structure du code et les conventions sont dans [`ar-war/README.md`](ar-war/README.md) pour le jeu et dans [`landing-page/README.md`](landing-page/README.md) pour le site.

## Plateformes prises en charge

Seul **Android (7.0+)** est actuellement testé et pris en charge. Le projet n'a jamais été testé sur iOS (aucun environnement macOS/iPhone côté mainteneur) : si tu disposes d'un Mac et d'un iPhone et souhaites aider à porter le jeu sur iOS, consulte l'[issue #16](https://github.com/ckan-cheick/ar-war/issues/16).

## Vérifier le jeu

Le projet et la CI utilisent **Flutter 3.47.0** (Dart SDK `^3.8.1`).

```
cd ar-war
flutter analyze
flutter test test/game test/app_themes_test.dart test/design_tokens_test.dart
```

`test/screen_matrix_test.dart` est à part : il compare les écrans à des images de référence qui ne sont pas dans le dépôt. Il échoue donc tant que tu ne les as pas créées avec `flutter test --update-goldens test/screen_matrix_test.dart`.

Les tests ne remplacent pas un essai sur téléphone pour la caméra, la visée, les sons et le réseau.

## Vérifier le site

```
cd landing-page
pnpm install
pnpm lint
pnpm build
```

## Images et sons

Tout ce qui est dans le dépôt est fabriqué par les scripts de `ar-war/tool/assets_src/`. N'ajoute pas d'image, de modèle 3D ou de son venu d'ailleurs sans indiquer son auteur et sa licence, qui doit permettre la redistribution.

## Licence

En proposant du code, tu acceptes qu'il soit publié sous la [licence MIT](LICENSE) du projet.
