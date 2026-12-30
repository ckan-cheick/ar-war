import Link from "next/link";
import { legalLinks, site } from "@/lib/site";
import { Letters } from "./Letters";
import { SourceLink } from "./SourceLink";

/** `stage` : sur l'accueil, le bas de la page laisse voir la scène 3D. */
export function Footer({ stage = false }: { stage?: boolean }) {
  return (
    <footer id="pied" className={stage ? "front pt-20" : "front bg-bg pt-16"}>
      <div className="shell pb-10">
      <div className="grid grid-cols-2 gap-x-6 gap-y-10 border-t border-rule pt-10 lg:grid-cols-[2fr_1fr_1fr_1fr]">
        <div className="col-span-2 lg:col-span-1">
          {!stage && <p className="display mb-4 text-[2rem] leading-none">AR War</p>}
          <p className="max-w-[34ch] text-soft">Un jeu de tir en réalité augmentée. Joue seulement avec des personnes d&apos;accord, dans un endroit dégagé.</p>
          <p className="mt-4"><SourceLink /></p>
        </div>
        <nav aria-label="Le jeu">
          <h2 className="font-bold">Le jeu</h2>
          <ul className="mt-3">
            {[["/#modes", "Modes"], ["/#arsenal", "Arsenal"], ["/#series", "Séries"], ["/#questions", "Questions"]].map(([href, label]) => (
              <li key={href}><Link href={href} className="inline-block py-1.5 text-soft hover:text-fg">{label}</Link></li>
            ))}
          </ul>
        </nav>
        {[{ title: "Aide", items: ["/support", "/securite", "/donnees"] }, { title: "Légal", items: ["/confidentialite", "/conditions", "/mentions-legales"] }].map((g) => (
          <nav key={g.title} aria-label={g.title}>
            <h2 className="font-bold">{g.title}</h2>
            <ul className="mt-3">
              {legalLinks.filter((l) => g.items.includes(l.href)).map((l) => (
                <li key={l.href}><Link href={l.href} className="inline-block py-1.5 text-soft hover:text-fg">{l.label}</Link></li>
              ))}
            </ul>
          </nav>
        ))}
      </div>
      <p className="mt-14 text-small text-soft">© {site.year} {site.publisher || "AR War"}. Google Play et Android sont des marques de Google LLC.</p>
      </div>
      {stage && <Letters />}
    </footer>
  );
}
