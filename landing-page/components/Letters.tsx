"use client";

import { letters } from "./stage/state";

/** Zone du pied de page où la scène 3D pose les lettres. Un clic fait sauter la lettre visée. */
export function Letters() {
  return (
    <div className="letters" aria-hidden="true" onPointerDown={(e) => void (letters.kick = (e.clientX / innerWidth) * 2 - 1)}>
      <p className="static-shot display shell pt-16 text-giant">AR War</p>
    </div>
  );
}
