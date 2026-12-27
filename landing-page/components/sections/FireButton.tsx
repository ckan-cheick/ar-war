"use client";

import { useEffect, useState } from "react";
import { gun } from "../stage/state";

/** Le bouton FEU du jeu, qui marche vraiment : maintenir pour tirer sur le drone. */
export function FireButton() {
  const [hot, setHot] = useState(false);
  const [down, setDown] = useState(0);

  useEffect(() => {
    const count = () => setDown((n) => n + 1);
    addEventListener("arwar:drone", count);
    return () => {
      removeEventListener("arwar:drone", count);
      gun.trigger = false;
    };
  }, []);

  const press = (on: boolean) => {
    gun.trigger = on;
    setHot(on);
  };

  return (
    <div data-rise="now" data-delay="0.85" className="motion-only flex shrink-0 flex-col items-center gap-3">
      <button
        type="button"
        className="fire-button"
        data-hot={hot}
        aria-label="Feu : maintenir pour tirer, avec le son"
        onPointerDown={(e) => {
          e.currentTarget.setPointerCapture(e.pointerId);
          press(true);
        }}
        onPointerUp={() => press(false)}
        onPointerCancel={() => press(false)}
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
      <p className="figures text-small text-soft" aria-live="polite">
        {down === 0 ? "Maintiens" : down === 1 ? "1 drone abattu" : `${down} drones abattus`}
      </p>
    </div>
  );
}
