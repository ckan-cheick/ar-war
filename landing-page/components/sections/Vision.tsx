"use client";

import Image from "next/image";
import { visions } from "@/lib/game";
import { useSteps } from "../useSteps";

const alts = ["Vue normale du jeu, avec trois drones dans la pièce", "La même scène en vision nocturne, toute verte", "La même scène en vision thermique : les drones ressortent en orange"];

export function Vision() {
  const { section, step, go } = useSteps(visions.length);
  return (
    <section ref={section} id="vision" className="pin front tone-night bg-bg text-fg" style={{ "--length": "360svh" } as React.CSSProperties}>
      <div className="pinned shell flex flex-col items-center justify-center gap-8">
        <h2 data-split className="display text-center text-title">Change de regard</h2>
        <div data-frame className="relative aspect-[1600/739] w-full max-w-[min(1180px,132svh)] overflow-clip rounded-[clamp(12px,2vw,28px)] ring-[clamp(5px,0.8vw,10px)] ring-lift">
          {visions.map((v, i) => (
            <Image key={v.key} data-shot={v.key} src={`/ecrans/${v.key}.webp`} alt={alts[i]} fill sizes="(min-width: 1240px) 1180px, 92vw" className="object-cover motion-reduce:!relative motion-reduce:!h-auto motion-reduce:rounded-xl" />
          ))}
        </div>
        <div className="motion-only flex gap-8" role="group" aria-label="Choisir une vision">
          {visions.map((v, i) => (
            <button key={v.key} type="button" aria-pressed={i === step} onClick={() => go(i)} className="min-h-12 border-b-2 border-transparent text-lead text-soft transition-colors duration-200 hover:text-fg aria-pressed:border-fg aria-pressed:text-fg">
              {v.name}
            </button>
          ))}
        </div>
        <p className="max-w-[52ch] text-center text-soft">Un filtre d&apos;ambiance, à activer en pleine partie. Il n&apos;éclaire pas une pièce noire : garde la lumière allumée.</p>
      </div>
    </section>
  );
}
