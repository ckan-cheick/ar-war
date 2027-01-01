# Politique de sécurité / Security Policy

## Versions prises en charge / Supported versions

Seule la dernière version mineure publiée sur `main` reçoit des correctifs de sécurité :

| Version | Prise en charge / Supported |
| --- | --- |
| `1.8.x` | Oui / Yes |
| `< 1.8` | Non / No |

## Signaler une vulnérabilité / Reporting a vulnerability

**Ne crée pas d'issue publique** pour une faille de sécurité.

1. **Méthode recommandée** : ouvre un signalement privé via [GitHub Private Vulnerability Reporting](https://github.com/ckan-cheick/ar-war/security/advisories/new).
2. **Alternative par e-mail** : écris à **kanoutecheickne31@gmail.com** en précisant `[SECURITY] AR War` dans l'objet.

Indique si possible :
- le composant touché (`ar-war/` Android, protocole LAN multijoueur, ou `landing-page/`) ;
- les étapes permettant de reproduire le problème ;
- l'impact estimé et, si tu en as une, une piste de correctif.

Tu recevras un accusé de réception sous **72 heures**, puis un suivi jusqu'à la publication du correctif.

## Périmètre connu / Known design notes

- **Caméra** : les images sont analysées localement sur l'appareil et ne sont jamais enregistrées ni transmises.
- **Duel réel (Wi-Fi local)** : les échanges sur réseau local (TCP `47811` / UDP `47810`) ne sont pas chiffrés et sont destinés à un réseau Wi-Fi de confiance ou un partage de connexion entre joueurs, comme documenté sur [arwar.vercel.app/confidentialite](https://arwar.vercel.app/confidentialite).
