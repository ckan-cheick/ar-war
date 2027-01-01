import type { Metadata } from "next";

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
  /** Téléchargement direct de l'APK Android (hébergé sur GitHub Releases). */
  apkUrl: "https://github.com/ckan-cheick/ar-war/releases/download/v1.8.1/AR-WAR-1.8.1.apk",
  /** Lien de la fiche Google Play. Vide : le site propose l'APK GitHub et annonce Google Play. */
  playStoreUrl: "",
  /** Nom de la personne ou de la société qui publie le jeu. */
  publisher: "Cheickné Kanouté",
  /** Profil GitHub de l'éditeur. */
  publisherUrl: "https://github.com/ckan-cheick",
  /** Adresse e-mail publique (support et demandes sur les données). */
  contactEmail: "kanoutecheickne31@gmail.com",
  /** Pays de l'éditeur, pour le droit applicable. */
  country: "Mali",
  /** Hébergeur du site, pour les mentions légales. */
  host: "Vercel Inc., 440 N Barranca Avenue #4133, Covina, CA 91723, États-Unis",
  /** Date affichée sur les pages légales. */
  updated: "30 décembre 2026",
  /** Dates ISO pour le sitemap et les données structurées. */
  legalUpdatedIso: "2026-12-30",
  siteUpdatedIso: "2027-01-01",
  year: 2026,
} as const;

export const defaultOgImage = {
  url: "/partage.jpg",
  width: 1200,
  height: 630,
  alt: "AR War : le fusil KR-7 Harmattan face à un drone en réalité augmentée",
} as const;

export function pageMeta({ title, description, path }: { title: string; description: string; path: string }): Metadata {
  const fullTitle = `${title} | ${site.name}`;
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: {
      type: "website",
      locale: "fr_FR",
      siteName: site.name,
      url: `${site.url}${path}`,
      title: fullTitle,
      description,
      images: [defaultOgImage],
    },
    twitter: {
      card: "summary_large_image",
      title: fullTitle,
      description,
      images: [defaultOgImage.url],
    },
  };
}

export const legalLinks = [
  { href: "/confidentialite", label: "Confidentialité" },
  { href: "/conditions", label: "Conditions d'utilisation" },
  { href: "/securite", label: "Jouer sans danger" },
  { href: "/donnees", label: "Effacer mes données" },
  { href: "/mentions-legales", label: "Mentions légales" },
  { href: "/support", label: "Support" },
] as const;
