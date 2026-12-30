# AR War, le site

Page d'accueil animée en 3D et pages demandées par Google Play. Next.js 16, React Three Fiber, GSAP, Lenis, Tailwind 4.

```
pnpm install
pnpm dev        http://localhost:3000
pnpm build      version de production
pnpm start
```

## Informations de l'éditeur

Tout est dans `lib/site.ts` : `publisher`, `contactEmail`, `country`, `host`, `playStoreUrl` (encore vide : le jeu n'est pas sur Google Play). Tant qu'une valeur est vide, les pages légales montrent un repère orange « à compléter ». Le site est en ligne sur <https://arwar.vercel.app> ; pour une autre adresse, règle la variable `NEXT_PUBLIC_SITE_URL`.

## Pour la fiche Google Play

| Champ | Valeur |
|---|---|
| Règles de confidentialité | `/confidentialite` |
| Suppression des données | `/donnees` (le jeu n'a pas de compte) |
| Site et support | `/` et `/support` |

Formulaire « Sécurité des données », d'après le code du jeu 1.8.1 et la page de Google sur ML Kit. À relire avant l'envoi :

- Données collectées : oui, par ML Kit seulement. « Identifiants de l'appareil ou autres » et « Infos et performances de l'application » (diagnostics).
- Données partagées avec des tiers : non. Chiffrées en transit : oui.
- Photos, vidéos, position, contacts, micro : non collectés.
- Publicité : non. Achats : non.

## Où est quoi

- `lib/game.ts` : armes, modes, séries et questions, repris du code du jeu.
- `components/stage/` : la scène 3D (une seule, fixe derrière la page). `state.ts` fait le lien avec le défilement.
- `components/Director.tsx` : GSAP, défilement doux, entrées des textes, passage à la nuit.
- `components/sections/` : les sections de la page d'accueil.
- `components/stage/Hero3D.tsx` : le haut de page (arme en main, drones, tir). `Footer3D.tsx` : les lettres de nuit du pied de page.
- `public/salon-large.webp` et `salon-haut.webp` : le salon, rendu par `ar-war/tool/assets_src/web_room.py`. `public/models/lettres.glb` vient de `web_letters.py`.
- `public/models/` : modèles du jeu, exportés par `ar-war/tool/assets_src/web_models.py`.

Si le visiteur demande moins d'animations dans son système, la 3D est remplacée par des images et la page se lit à la suite.
