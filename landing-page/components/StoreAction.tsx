import { site } from "@/lib/site";

/** Bouton Google Play, ou téléchargement direct de l'APK tant que la fiche n'existe pas (voir `playStoreUrl`). */
export function StoreAction({ compact = false }: { compact?: boolean }) {
  const isStore = Boolean(site.playStoreUrl);
  const href = isStore ? site.playStoreUrl : site.apkUrl;
  const label = isStore
    ? (compact ? "Télécharger" : "Télécharger sur Google Play")
    : (compact ? "Télécharger l'APK" : `Télécharger l'APK (v${site.version})`);

  return (
    <a
      href={href}
      download={isStore ? undefined : `AR-WAR-${site.version}.apk`}
      className="button"
      style={compact ? { minHeight: 44, padding: "8px 18px", fontSize: "1rem" } : undefined}
    >
      {label}
    </a>
  );
}
