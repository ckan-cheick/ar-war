import { site } from "@/lib/site";

/** Bouton Google Play, ou annonce tant que la fiche n'existe pas (voir `playStoreUrl`). */
export function StoreAction({ compact = false }: { compact?: boolean }) {
  if (site.playStoreUrl) {
    return (
      <a href={site.playStoreUrl} className="button" style={compact ? { minHeight: 44, padding: "8px 18px", fontSize: "1rem" } : undefined}>
        {compact ? "Télécharger" : "Télécharger sur Google Play"}
      </a>
    );
  }
  return <span className={compact ? "text-small text-soft" : "text-lead font-bold"}>Bientôt sur Google Play</span>;
}
