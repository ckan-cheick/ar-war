# AR War

**Français** · [English](README.en.md)

[![CI](https://github.com/ckan-cheick/ar-war/actions/workflows/ci.yml/badge.svg)](https://github.com/ckan-cheick/ar-war/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/ckan-cheick/ar-war?label=APK)](https://github.com/ckan-cheick/ar-war/releases/latest)
[![License: MIT](https://img.shields.io/badge/Licence-MIT-blue.svg)](LICENSE)
[![Android 7+](https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white)](https://github.com/ckan-cheick/ar-war/releases/latest)
[![Site](https://img.shields.io/badge/Site-arwar.vercel.app-ff5a1f)](https://arwar.vercel.app/)

Jeu de tir en réalité augmentée (FPS AR) open source pour Android, développé en Flutter. La caméra est le décor : ton téléphone devient l'arme, tu bouges pour de vrai dans ta pièce et tu affrontes des drones virtuels ou tes amis sur le même Wi-Fi — sans serveur, sans compte et sans publicité.

**[Voir le site](https://arwar.vercel.app/)** · **[Télécharger l'APK (v1.8.1)](https://github.com/ckan-cheick/ar-war/releases/latest)** · **[Signaler un bug / Proposer une idée](https://github.com/ckan-cheick/ar-war/issues/new/choose)**

> **English summary:** AR War is an open-source augmented reality FPS shooter for Android built with Flutter and Google ML Kit on-device pose detection. Play solo against virtual drones, target friends in real life, or host 2–8 player local Wi-Fi (LAN) multiplayer duels with no server, no account, and no ads. Read the full documentation in English in **[README.en.md](README.en.md)**.

![Une partie d'AR War : un drone dans le viseur du fusil d'assaut](ar-war/livraison/apercu.png)

## Trois modes de jeu

| Mode | Téléphones | Principe |
| --- | --- | --- |
| **Survie** | 1 | Des vagues de drones armés entrent dans la pièce (3 types de drones, ravitaillements) |
| **Cible libre** | 1 | Le jeu repère une vraie personne par caméra et lui donne 500 PV virtuels (3 min) |
| **Duel réel** | 2 à 8, même Wi-Fi | Chacun pour soi ou en équipes, séries d'éliminations (3/5/7), sans internet ni serveur |

Cinq armes (`P-17 Sahel`, `KR-7 Harmattan`, `LR-50 Faucon`, `SG-12 Baobab`, `MX-9 Mamba`), trois grenades (explosive, aveuglante, fumigène), trois filtres de vision (normale, nocturne, thermique), suivi visuel des murs même sans gyroscope : voir la [description complète](ar-war/livraison/DESCRIPTION.md).

## Essayer rapidement (APK)

Pour tester sans compiler le projet, télécharge l'APK depuis la dernière [Release GitHub](https://github.com/ckan-cheick/ar-war/releases/latest) sur un téléphone Android 7.0 ou plus récent (caméra arrière requise).

## Compiler depuis les sources

Il faut [Flutter](https://docs.flutter.dev/get-started/install) **3.47.0** (ou compatible avec Dart SDK `^3.8.1`) et un vrai téléphone Android 7.0+ : la caméra et les capteurs sont indispensables.

```bash
git clone https://github.com/ckan-cheick/ar-war.git
cd ar-war/ar-war
flutter pub get
flutter run --release
```

Pour lancer le site web (`landing-page/`), avec Node.js 24+ et pnpm :

```bash
cd ar-war/landing-page
pnpm install
pnpm dev
```

## Où est quoi

| Dossier | Contenu |
| --- | --- |
| [`ar-war/`](ar-war) | Le jeu Android, en Flutter, Dart et Kotlin ([guide d'architecture](ar-war/README.md)) |
| [`ar-war/tool/assets_src/`](ar-war/tool/assets_src) | Les scripts Blender et Python qui fabriquent les modèles 3D, images et sons |
| [`landing-page/`](landing-page) | La vitrine 3D et les pages légales, en Next.js 16 / React Three Fiber ([guide du site](landing-page/README.md)) |

## État du projet

Version **1.8.1**, testée principalement sur Samsung Galaxy A16. Le jeu n'est pas encore publié sur Google Play. Seul **Android (7.0+)** est pris en charge et testé : le jeu n'a jamais été testé sur iOS (le mainteneur travaille sous Windows). Les dossiers `ios/`, `web/` et desktop viennent du modèle Flutter par défaut et ne sont pas maintenus — les contributions pour porter le jeu sur iOS sont bienvenues (voir l'[issue #16](https://github.com/ckan-cheick/ar-war/issues/16)).

## Jouer sans danger et vie privée

- Ne vise que des personnes qui ont accepté de jouer.
- Joue dans un endroit bien éclairé et dégagé, jamais près d'une route, d'un escalier ou du vide.
- N'utilise pas d'objet qui ressemble à une vraie arme dans un lieu public.

Les images de la caméra sont analysées localement sur le téléphone. Elles ne sont ni enregistrées ni envoyées. Le module Google ML Kit peut transmettre des statistiques techniques de diagnostic, sans image ([politique de confidentialité](https://arwar.vercel.app/confidentialite)).

## Contribuer

Les rapports de bugs, idées, traductions et pull requests sont bienvenus (en français ou en anglais) :

- Guide de contribution : [`CONTRIBUTING.md`](CONTRIBUTING.md)
- Code de conduite : [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)
- Signaler une faille de sécurité : [`SECURITY.md`](SECURITY.md)
- Premières pistes d'aide : [issues `good first issue`](https://github.com/ckan-cheick/ar-war/labels/good%20first%20issue)

## Licence

[MIT](LICENSE), images et sons compris.

Certains composants gardent leur propre licence :

- la police **Roboto Condensed** : Apache 2.0, texte joint à côté des fichiers ;
- **Google ML Kit**, téléchargé à la compilation du jeu : [conditions de Google](https://developers.google.com/ml-kit/terms) (non libre) ;
- **GSAP**, installé avec le site : [licence gratuite de GSAP](https://gsap.com/standard-license) (non libre).
