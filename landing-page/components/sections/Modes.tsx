"use client";

import Image from "next/image";
import { modes } from "@/lib/game";
import { useSteps } from "../useSteps";

export function Modes() {
  const { section, step, go } = useSteps(modes.length);
  return (
    <section ref={section} id="modes" className="pin" style={{ "--length": "420svh" } as React.CSSProperties}>
      <h2 className="sr-only">Les trois modes de jeu</h2>
      <div className="pinned shell flex flex-col justify-end pb-10 wide:justify-center wide:pb-0">
        <div className="front wide:max-w-[36%]">
          <div className="steps">
            {modes.map((m, i) => (
              <article key={m.key} data-on={i === step}>
                <Image src={`/ecrans/${m.key}.webp`} alt={`Capture du mode ${m.name} dans AR War : ${m.title.toLowerCase()}`} width={1600} height={739} className="static-shot mb-6 rounded-md" />
                <h3 className="display text-title">{m.title}</h3>
                <p className="mt-5 max-w-[46ch] text-lead text-soft">{m.text}</p>
                <p className="mt-5 font-bold">{m.fact}</p>
              </article>
            ))}
          </div>
          <div className="motion-only mt-8 flex gap-6 wide:mt-12" role="group" aria-label="Choisir un mode">
            {modes.map((m, i) => (
              <button key={m.key} type="button" aria-pressed={i === step} onClick={() => go(i)} className="min-h-12 border-b-2 border-transparent text-soft transition-colors duration-200 hover:text-fg aria-pressed:border-fg aria-pressed:font-bold aria-pressed:text-fg">
                {m.name}
              </button>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
