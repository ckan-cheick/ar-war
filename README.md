# AR War

[![CI](https://github.com/ckan-cheick/ar-war/actions/workflows/ci.yml/badge.svg)](https://github.com/ckan-cheick/ar-war/actions/workflows/ci.yml)

Jeu de tir en réalité augmentée pour Android. La caméra est le décor : ton téléphone devient l'arme, tu bouges pour de vrai et tu vises des drones virtuels ou tes amis.

**[Voir le site](https://arwar.vercel.app/)**

*An open source augmented reality shooter for Android, built with Flutter. No server, no account: duels run over local Wi-Fi. The code comments and docs are in French.*

![Une partie d'AR War : un drone dans le viseur du fusil d'assaut](ar-war/livraison/apercu.png)

## Trois modes

| Mode | Téléphones | Principe |
|---|---|---|
| Survie | 1 | des vagues de drones entrent dans la pièce |
| Cible libre | 1 | le jeu repère une vraie personne et lui donne une vie virtuelle |
| Duel réel | 2 à 8, même Wi-Fi | chacun pour soi ou en équipes |

Armes, grenades, séries d'éliminations et commandes : voir la [description complète](ar-war/livraison/DESCRIPTION.md).

## Essayer

Il faut [Flutter](https://docs.flutter.dev/get-started/install) 3.44 ou plus récent et un vrai téléphone Android 7 ou plus : la caméra et les capteurs sont indispensables.

```
git clone https://github.com/ckan-cheick/ar-war.git
cd ar-war/ar-war
flutter pub get
flutter run --release
```

Pour le site, avec Node.js et pnpm :

```
cd ar-war/landing-page
pnpm install
pnpm dev
```

## Où est quoi

| Dossier | Contenu |
|---|---|
| [`ar-war/`](ar-war) | Le jeu, en Flutter et Kotlin |
| [`ar-war/tool/assets_src/`](ar-war/tool/assets_src) | Les scripts Blender et Python qui fabriquent les images et les sons |
| [`landing-page/`](landing-page) | Le site et les pages légales, en Next.js |

## État du projet

Version 1.8.1, essayée surtout sur des Samsung Galaxy A16. Le jeu n'est pas encore sur Google Play. Seul Android est pris en charge : les dossiers iOS, web et ordinateur viennent du modèle de départ et n'ont pas été adaptés.

## Jouer sans danger

- Ne vise que des personnes qui ont accepté de jouer.
- Joue dans un endroit dégagé, jamais près d'une route ou d'un escalier.
- N'utilise pas d'objet qui ressemble à une vraie arme dans un lieu public.

Les images de la caméra sont analysées sur le téléphone. Elles ne sont ni enregistrées ni envoyées. Le module de détection de Google (ML Kit) peut transmettre des statistiques techniques, sans image.

## Contribuer

Les idées, les rapports de bugs et le code sont bienvenus : voir [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Licence

[MIT](LICENSE), images et sons compris. La structure de l'application vient de [Flutter Starter Kit](https://github.com/Ifiboys/flutter_starter_kit), d'Ephraim Dokson Oladokun.

Certains composants gardent leur propre licence :

- la police Roboto Condensed : Apache 2.0, texte joint à côté des fichiers ;
- ML Kit, téléchargé à la compilation du jeu : [conditions de Google](https://developers.google.com/ml-kit/terms), ce n'est pas un logiciel libre ;
- GSAP, installé avec le site : [licence gratuite de GSAP](https://gsap.com/standard-license), ce n'est pas une licence libre.
