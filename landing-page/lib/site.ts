/**
 * Tout ce qui dépend de l'éditeur du jeu :
 * les pages légales affichent « à compléter » tant qu'une valeur est vide.
 */
export const site = {
  name: "AR War",
  version: "1.8.1",
  packageId: "com.cheickne.arwar",
  /** Adresse publique du site, sans barre finale. */
  url: process.env.NEXT_PUBLIC_SITE_URL ?? "https://arwar.vercel.app",
  /** Code source public. */
  sourceUrl: "https://github.com/ckan-cheick/ar-war",
  /** Lien de la fiche Google Play. Vide : le site annonce « Bientôt sur Google Play ». */
  playStoreUrl: "",
  /** Nom de la personne ou de la société qui publie le jeu. */
  publisher: "Cheickné Kanouté",
  /** Adresse e-mail publique (support et demandes sur les données). */
  contactEmail: "kanoutecheickne31@gmail.com",
  /** Pays de l'éditeur, pour le droit applicable. */
  country: "Mali",
  /** Hébergeur du site, pour les mentions légales. */
  host: "Vercel Inc., 440 N Barranca Avenue #4133, Covina, CA 91723, États-Unis",
  /** Date affichée sur les pages légales. */
  updated: "30 décembre 2026",
  year: 2026,
} as const;

export const legalLinks = [
  { href: "/confidentialite", label: "Confidentialité" },
  { href: "/conditions", label: "Conditions d'utilisation" },
  { href: "/securite", label: "Jouer sans danger" },
  { href: "/donnees", label: "Effacer mes données" },
  { href: "/mentions-legales", label: "Mentions légales" },
  { href: "/support", label: "Support" },
] as const;
