"use client";

import { useFrame, useThree } from "@react-three/fiber";
import { useRef } from "react";
import * as THREE from "three";
import { useModel, useSheet } from "./models";
import { mix, pointer, scroll, smooth, steps } from "./state";

/** Où et quand tombent les cinq bombes (avancement de la section, position en part d'écran, taille). */
const BOMBS = [
  { at: 0.74, x: -0.02, y: -0.3, s: 0.34 },
  { at: 0.78, x: 0.34, y: -0.24, s: 0.28 },
  { at: 0.82, x: 0.14, y: -0.34, s: 0.42 },
  { at: 0.87, x: 0.42, y: -0.36, s: 0.36 },
  { at: 0.91, x: 0.24, y: -0.2, s: 0.5 },
];

export function Series3D() {
  const striker = useModel("striker", "x");
  const heavy = useModel("heavy", "x");
  const blast = useSheet("/fx/explosion.webp", 5, 4, BOMBS.length);
  const first = useRef<THREE.Group>(null);
  const second = useRef<THREE.Group>(null);
  const bombs = useRef<(THREE.Sprite | null)[]>([]);
  const { viewport } = useThree();

  useFrame(({ clock }, dt) => {
    const { width: vw, height: vh } = viewport, tall = vw / vh < 0.9, t = clock.elapsedTime, unit = tall ? Math.min(vw, vh * 0.62) : vw;
    const on = scroll.seriesIn > 0 && scroll.visionIn < 1;
    const a = first.current!, b = second.current!;
    const at = steps(scroll.series, 3), out = scroll.visionIn;
    const come = smooth(0.25, 1, scroll.seriesIn), jam = smooth(0.35, 1, at) * (1 - smooth(1.2, 1.6, at)), strike = smooth(1.3, 2, at);

    a.visible = on && strike < 1;
    if (a.visible) {
      const twitch = jam * (Math.sin(t * 23) > 0.6 ? 0.012 : 0);
      a.position.set(((tall ? 0 : 0.16) + twitch + (1 - come) * 0.3 + strike * 0.7) * vw + Math.sin(t * 0.8) * 0.02 * vw, ((tall ? 0.2 : 0.06) + (1 - come) * 0.5 + strike * 0.4) * vh + Math.sin(t * 1.6) * 0.015 * vh, mix(-14, 0, come) + smooth(0, 0.3, scroll.series) * 0.8);
      a.rotation.set(0.12 + (1 - come) * 0.5, Math.PI + 0.35 - pointer.x * 0.35 - jam * 0.6, Math.sin(t * 0.8 + 1.5) * -0.09 - strike * 0.5);
      a.scale.setScalar((tall ? 0.78 : 0.44) * unit);
    }
    b.visible = on && strike > 0;
    if (b.visible) {
      const shake = smooth(0.72, 0.78, scroll.series) * (1 - smooth(0.93, 0.99, scroll.series)) * 0.004;
      b.position.set((tall ? 0 : 0.2) * vw + Math.sin(t * 61) * shake * vw, ((tall ? 0.26 : 0.19) + (1 - strike) * 0.75 + out * 0.9) * vh + Math.sin(t * 1.2) * 0.01 * vh, 0);
      b.rotation.set(-0.12, Math.PI + 0.25 - pointer.x * 0.25, Math.sin(t * 0.7) * 0.05);
      b.scale.setScalar((tall ? 0.8 : 0.46) * unit);
    }
    for (const m of [striker, heavy]) for (let i = 0; i < 4; i++) if (m.parts[`rotor${i}`]) m.parts[`rotor${i}`].rotation.y += Math.min(dt, 0.05) * (i % 2 ? 34 : -34);

    BOMBS.forEach((q, i) => {
      const s = bombs.current[i];
      if (!s) return;
      const life = (scroll.series - q.at) / 0.11;
      s.visible = on && life > 0 && life < 1;
      if (!s.visible) return;
      blast.show(i, life * 19);
      s.position.set((tall ? q.x * 1.1 - 0.2 : q.x) * vw, (q.y + life * 0.05 + (tall ? 0.22 : 0)) * vh, 1.2);
      s.scale.setScalar(q.s * (tall ? 1.6 : 1) * vw * (0.7 + life * 0.5));
    });
  });

  return (
    <>
      <group ref={first} visible={false}>
        <primitive object={striker.object} />
      </group>
      <group ref={second} visible={false}>
        <primitive object={heavy.object} />
      </group>
      {BOMBS.map((q, i) => (
        <sprite key={q.at} ref={(el) => void (bombs.current[i] = el)} visible={false}>
          <spriteMaterial map={blast.maps[i]} transparent depthWrite={false} depthTest={false} toneMapped={false} />
        </sprite>
      ))}
    </>
  );
}
