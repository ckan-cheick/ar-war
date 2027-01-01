import { site } from "@/lib/site";

/** Bouton Google Play, ou lien vers la release APK GitHub tant que la fiche n'existe pas (voir `playStoreUrl`). */
export function StoreAction({ compact = false }: { compact?: boolean }) {
  const href = site.playStoreUrl || site.releaseUrl;
  const label = site.playStoreUrl
    ? (compact ? "Télécharger" : "Télécharger sur Google Play")
    : (compact ? "APK Android" : `Télécharger l'APK (v${site.version})`);

  return (
    <a href={href} className="button" style={compact ? { minHeight: 44, padding: "8px 18px", fontSize: "1rem" } : undefined}>
      {label}
    </a>
  );
}
