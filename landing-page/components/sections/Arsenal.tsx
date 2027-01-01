"use client";

import Image from "next/image";
import { useEffect, useRef } from "react";
import { weapons } from "@/lib/game";
import { useSteps } from "../useSteps";

const top = { damage: 208, rate: 900, magazine: 32, range: 60 };

export function Arsenal() {
  const { section, step, go } = useSteps(weapons.length);
  const nav = useRef<HTMLDivElement>(null);

  // Sur mobile la liste défile : garder l'arme affichée en vue.
  useEffect(() => {
    const list = nav.current, item = list?.children[step] as HTMLElement | undefined;
    if (list && item) list.scrollTo({ left: item.offsetLeft - (list.clientWidth - item.offsetWidth) / 2, behavior: "smooth" });
  }, [step]);

  return (
    <section ref={section} id="arsenal" className="pin" style={{ "--length": "620svh" } as React.CSSProperties}>
      <h2 className="sr-only">Arsenal : cinq armes</h2>
      <div className="pinned flex flex-col justify-between pb-8 pt-24 md:pb-12">
        <div className="steps behind motion-only" aria-hidden="true">
          {weapons.map((w, i) => (
            <p key={w.key} data-on={i === step} className="display shell text-giant">
              {w.name}
            </p>
          ))}
        </div>
        <div className="front shell grid items-end gap-6 md:grid-cols-[1fr_auto] md:gap-12">
          <div className="steps">
            {weapons.map((w, i) => {
              const hit = w.damage.includes("×") ? 208 : Number(w.damage);
              const stats = [
                { label: "Dégâts", value: w.damage, part: hit / top.damage },
                { label: "Cadence", value: `${w.rate} /min`, part: w.rate / top.rate },
                { label: "Chargeur", value: `${w.magazine}`, part: w.magazine / top.magazine },
                { label: "Portée", value: `${w.range} m`, part: w.range / top.range },
              ];
              return (
                <article key={w.key} data-on={i === step}>
                  <Image src={`/armes/${w.key}.webp`} alt={`${w.code} ${w.name}, ${w.kind.toLowerCase()} dans AR War`} width={550} height={287} className="static-shot mb-6 h-40 w-auto" />
                  <h3 className="text-title font-bold leading-none tracking-tight">{w.code} {w.name}</h3>
                  <p className="mt-3 max-w-[48ch] text-lead text-soft">{w.kind}. {w.line}</p>
                  <dl className="mt-6 grid max-w-2xl grid-cols-2 gap-x-8 gap-y-4 sm:grid-cols-4">
                    {stats.map((s) => (
                      <div key={s.label}>
                        <dt className="text-small text-soft">{s.label}</dt>
                        <dd className="figures text-[1.4rem] font-bold leading-tight">{s.value}</dd>
                        <div className="mt-2 h-[3px] bg-rule" aria-hidden="true">
                          <div className="stat-bar h-full origin-left bg-fg transition-transform duration-700 ease-[var(--out)]" style={{ "--part": Math.max(0.04, s.part), transform: `scaleX(${i === step ? Math.max(0.04, s.part) : 0})` } as React.CSSProperties} />
                        </div>
                      </div>
                    ))}
                  </dl>
                </article>
              );
            })}
          </div>
          <div ref={nav} className="motion-only scroll-quiet relative -mx-[var(--edge)] flex gap-6 overflow-x-auto px-[var(--edge)] md:mx-0 md:flex-col md:items-end md:gap-0 md:px-0" role="group" aria-label="Choisir une arme">
            {weapons.map((w, i) => (
              <button key={w.key} type="button" aria-pressed={i === step} onClick={() => go(i)} className="min-h-12 shrink-0 whitespace-nowrap text-soft transition-colors duration-200 hover:text-fg aria-pressed:font-bold aria-pressed:text-fg md:min-h-11">
                {w.kind}
              </button>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
