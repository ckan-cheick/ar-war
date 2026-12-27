import type { ReactNode } from "react";
import { site } from "@/lib/site";

/** Titre, résumé et corps d'une page d'information. */
export function LegalPage({ title, lead, dated = true, children }: { title: string; lead: string; dated?: boolean; children: ReactNode }) {
  return (
    <article>
      <h1 className="display text-title">{title}</h1>
      <p className="mt-6 max-w-[56ch] text-lead text-soft">{lead}</p>
      {dated && <p className="mt-6 text-small text-soft">Mis à jour le {site.updated}</p>}
      <div className="prose mt-14">{children}</div>
    </article>
  );
}

/** Valeur de lib/site.ts, ou un repère bien visible tant qu'elle est vide. */
export function Value({ of, label }: { of: string; label: string }) {
  return of ? <>{of}</> : <mark className="rounded-sm bg-fire px-1.5 text-ink">[{label} à compléter]</mark>;
}

export function Email() {
  return site.contactEmail ? <a href={`mailto:${site.contactEmail}`}>{site.contactEmail}</a> : <Value of="" label="adresse e-mail" />;
}
