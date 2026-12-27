# Direction de design : AR WAR

> Les valeurs ci-dessous correspondent à `lib/utils/theme/brand.dart`.

| Élément | Choix | Raison |
|---|---|---|
| Couleur de marque | `#FF5A1F` | orange de sécurité des gilets et bouchons de tir, lisible sur tous les décors |
| Variante de formes | `sharp` | angles vifs, matériel militaire |
| Mouvement | `energetic` | réponses rapides et franches |
| Police | Roboto Condensed (Apache 2.0) | chiffres et titres étroits, adaptés au paysage |
| Thème | `black` | l'image de l'arme et de la caméra porte la lumière |

## Principes

- **La caméra est le décor.** Tout ce qui est virtuel prend la lumière et la teinte mesurées par la caméra.
- **Centre libre.** Les informations restent sur les bords. Blanc pour informer, couleur seulement quand elle veut dire quelque chose (`GameColors`).
- **Pouces.** VISER à gauche, FEU à droite, réponse au contact et non au relâchement.
- **Jamais un inconnu.** Consignes de sécurité à la première ouverture.
- Aucune ombre, retour = `AppBackButton`, icônes Iconsax.
