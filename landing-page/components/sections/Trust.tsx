import Link from "next/link";
import { questions } from "@/lib/game";

export function Trust() {
  return (
    <div className="front tone-day bg-bg text-fg">
      <section className="shell grid gap-x-16 gap-y-20 py-28 md:grid-cols-2 md:py-44">
        <div>
          <h2 data-split className="display text-title">Ta caméra reste chez toi</h2>
          <p data-rise className="mt-7 max-w-[48ch] text-lead text-soft">Les images sont analysées sur ton téléphone, à l&apos;instant où tu joues. Aucune n&apos;est enregistrée, aucune n&apos;est envoyée. Pas de compte, pas de publicité.</p>
          <p data-rise className="mt-6"><Link href="/confidentialite" className="link inline-block py-2 font-bold">Lire la politique de confidentialité</Link></p>
        </div>
        <div className="md:mt-40">
          <h2 data-split className="display text-title">Joue sans te blesser</h2>
          <p data-rise className="mt-7 max-w-[48ch] text-lead text-soft">Dégage le sol, reste loin des escaliers et des routes. Et ne vise que des gens d&apos;accord : un inconnu n&apos;est pas une cible.</p>
          <p data-rise className="mt-6"><Link href="/securite" className="link inline-block py-2 font-bold">Voir les règles de sécurité</Link></p>
        </div>
      </section>
      <section id="questions" className="shell scroll-mt-24 grid gap-12 pb-28 md:grid-cols-[1fr_1.6fr] md:pb-44">
        <h2 data-split className="display text-title">Avant de tirer</h2>
        <div className="border-t border-rule">
          {questions.map((x) => (
            <details key={x.q} name="questions" className="group border-b border-rule">
              <summary className="flex min-h-[4.5rem] items-center justify-between gap-6 py-4 text-lead font-bold">
                {x.q}
                <svg viewBox="0 0 24 24" className="size-6 shrink-0 transition-transform duration-300 group-open:rotate-45" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true"><path d="M12 5v14M5 12h14" /></svg>
              </summary>
              <p className="max-w-[60ch] pb-7 text-soft">{x.a}</p>
            </details>
          ))}
        </div>
      </section>
    </div>
  );
}
