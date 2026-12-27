"use client";

import { useEffect, useRef, useState, type ReactNode } from "react";
import { gun, scroll } from "../stage/state";

/**
 * Le stand de tir du haut de page. À la souris : on vise avec le curseur et on clique n'importe où.
 * Au doigt et au clavier : le bouton FEU tire, l'arme suit seule le drone le plus proche.
 */
export function Range({ children }: { children: ReactNode }) {
  const section = useRef<HTMLElement>(null);
  const [hot, setHot] = useState(false);
  const [down, setDown] = useState(0);

  useEffect(() => {
    const el = section.current;
    if (!el) return;
    const press = (e: PointerEvent) => {
      if (e.pointerType !== "mouse" || e.button !== 0 || (e.target as Element).closest("a, button")) return;
      e.preventDefault();
      gun.manual = true;
      gun.trigger = true;
    };
    const release = () => {
      gun.trigger = false;
      setHot(false);
    };
    const aim = (e: PointerEvent) => {
      if (e.pointerType === "mouse") gun.manual = !(e.target as Element).closest?.(".fire-button") && scroll.hero < 0.9;
    };
    const count = () => setDown((n) => n + 1);
    el.addEventListener("pointerdown", press);
    addEventListener("pointermove", aim, { passive: true });
    for (const n of ["pointerup", "pointercancel", "blur"]) addEventListener(n, release);
    addEventListener("arwar:drone", count);
    return () => {
      el.removeEventListener("pointerdown", press);
      removeEventListener("pointermove", aim);
      for (const n of ["pointerup", "pointercancel", "blur"]) removeEventListener(n, release);
      removeEventListener("arwar:drone", count);
      gun.trigger = false;
    };
  }, []);

  const press = (on: boolean) => {
    if (on) gun.manual = false;
    gun.trigger = on;
    setHot(on);
  };

  const score = down === 1 ? "1 drone abattu" : `${down} drones abattus`;

  return (
    <section ref={section} id="accueil" className="range">
      {children}
      <div data-rise="now" data-delay="0.85" className="range-hud motion-only front">
        <p className="figures" aria-live="polite">
          {down > 0 ? score : (
            <>
              <span className="for-mouse">Clique sur un drone pour tirer</span>
              <span className="for-touch">Maintiens pour tirer</span>
            </>
          )}
        </p>
        <button
          type="button"
          className="fire-button"
          data-hot={hot}
          aria-label="Feu : maintenir pour tirer, avec le son"
          onPointerDown={(e) => {
            e.currentTarget.setPointerCapture(e.pointerId);
            press(true);
          }}
          onLostPointerCapture={() => press(false)}
          onContextMenu={(e) => e.preventDefault()}
          onKeyDown={(e) => {
            if (e.key === " " || e.key === "Enter") {
              e.preventDefault();
              press(true);
            }
          }}
          onKeyUp={() => press(false)}
          onBlur={() => press(false)}
        >
          FEU
        </button>
      </div>
    </section>
  );
}
