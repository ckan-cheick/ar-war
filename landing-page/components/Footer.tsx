import Link from "next/link";
import { legalLinks, site } from "@/lib/site";

export function Footer() {
  return (
    <footer className="front shell bg-bg pb-10 pt-16">
      <div className="grid gap-12 border-t border-rule pt-10 sm:grid-cols-2 lg:grid-cols-[2fr_1fr_1fr_1fr]">
        <div>
          <p className="display text-[2rem] leading-none">AR War</p>
          <p className="mt-4 max-w-[34ch] text-soft">Un jeu de tir en réalité augmentée. Joue seulement avec des personnes d&apos;accord, dans un endroit dégagé.</p>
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
    </footer>
  );
}
