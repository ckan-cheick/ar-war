"use client";

import dynamic from "next/dynamic";
import { useSyncExternalStore } from "react";

const Stage = dynamic(() => import("./stage/Stage"), { ssr: false });
const query = "(prefers-reduced-motion: no-preference)";

function subscribe(cb: () => void) {
  const m = matchMedia(query);
  m.addEventListener("change", cb);
  return () => m.removeEventListener("change", cb);
}

/** Charge la 3D après le texte, et seulement si le visiteur accepte le mouvement. */
export function StageLoader() {
  const motion = useSyncExternalStore(subscribe, () => matchMedia(query).matches, () => false);
  return (
    <>
      <div className="nightfall" aria-hidden="true" />
      <div className="stage">{motion && <Stage />}</div>
    </>
  );
}
