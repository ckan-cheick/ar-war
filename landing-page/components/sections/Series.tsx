"use client";

import { useEffect, useRef } from "react";
import { streaks } from "@/lib/game";
import { useSteps } from "../useSteps";

/** Parasites du jeu : grain grossier, rafraîchi 9 fois par seconde et peu contrasté pour ne pas clignoter. */
function Jam({ on }: { on: boolean }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const c = ref.current?.getContext("2d");
    if (!on || !c) return;
    const { width, height } = c.canvas;
    const draw = () => {
      const img = c.createImageData(width, height);
      for (let i = 0; i < img.data.length; i += 4) {
        const v = 40 + Math.random() * 170;
        img.data[i] = img.data[i + 1] = img.data[i + 2] = v;
        img.data[i + 3] = 255;
      }
      c.putImageData(img, 0, 0);
    };
    draw();
    const id = setInterval(draw, 110);
    return () => clearInterval(id);
  }, [on]);
  return (
    <div aria-hidden="true" className="motion-only pointer-events-none absolute inset-0 z-[15] overflow-clip transition-opacity duration-500" style={{ opacity: on ? 1 : 0 }}>
      <canvas ref={ref} width={240} height={135} className="h-full w-full opacity-30 [image-rendering:pixelated]" />
      {on && [3, 9, 5].map((h, i) => <div key={h} className="jam-bar" style={{ height: `${h}vh`, animationDelay: `${i * -0.9}s`, animationDuration: `${2.6 + i * 0.7}s` }} />)}
    </div>
  );
}

export function Series() {
  const { section, step } = useSteps(streaks.length);
  return (
    <section ref={section} id="series" className="pin" style={{ "--length": "460svh" } as React.CSSProperties}>
      <div className="pinned flex flex-col justify-between pb-10 pt-24 md:pb-14">
        <Jam on={step === 1} />
        <div className="steps behind" aria-hidden="true">
          {streaks.map((s, i) => (
            <p key={s.count} data-on={i === step} className="display shell figures motion-only text-[min(52vh,62vw)] leading-[0.8]">
              {s.count}
            </p>
          ))}
        </div>
        <div className="front shell">
          <h2 className="text-lead text-soft">Enchaîne les éliminations sans mourir, en duel</h2>
          <div className="steps mt-4">
            {streaks.map((s, i) => (
              <article key={s.count} data-on={i === step}>
                <h3 className="display text-title"><span className="sr-only">{s.count} éliminations : </span><span className="static-shot" aria-hidden="true">{s.count} </span>{s.name}</h3>
                <p className="mt-4 max-w-[44ch] text-lead text-soft">{s.text}</p>
              </article>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
