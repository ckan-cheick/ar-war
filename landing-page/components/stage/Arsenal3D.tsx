"use client";

import { useFrame, useThree } from "@react-three/fiber";
import { useMemo, useRef } from "react";
import * as THREE from "three";
import { weapons, type WeaponKey } from "@/lib/game";
import { useModel } from "./models";
import { pointer, rigs, scroll, smooth, steps } from "./state";

function Piece({ name, index }: { name: WeaponKey; index: number }) {
  const model = useModel(name, "z");
  const group = useRef<THREE.Group>(null);
  const turn = useRef<THREE.Group>(null);
  const { viewport, size } = useThree();
  const tmp = useMemo(() => new THREE.Vector3(), []);
  const rig = rigs[name];

  useFrame(({ clock }) => {
    const g = group.current!, { width: vw, height: vh } = viewport, tall = vw / vh < 0.9, t = clock.elapsedTime, unit = tall ? Math.min(vw, vh * 0.62) : vw;
    const off = index - steps(scroll.arsenal, weapons.length), away = Math.abs(off);
    const enter = smooth(0.2, 1, scroll.arsenalIn), out = scroll.seriesIn;
    g.visible = scroll.arsenalIn > 0 && out < 1 && away < 1;
    if (!g.visible) return;
    g.position.set(off * (tall ? 1.5 : 1.1) * vw, ((tall ? (size.height < 700 ? 0.19 : 0.1) : 0.05) - (1 - enter) * 0.9 + out * 1.1) * vh + Math.sin(t * 1.1 + index) * 0.008 * vh, 0);
    g.rotation.z = -0.05 + off * 0.35;
    g.scale.setScalar((tall ? 0.88 : 0.56) * rig.size * unit);
    turn.current!.rotation.set(pointer.y * 0.12, Math.PI / 2 - 0.32 + off * 2.4 + pointer.x * 0.55 + (1 - enter) * 1.4, 0);
    // Rechargement joué par le défilement : le chargeur arrive, la culasse claque quand l'arme se pose.
    const { mag, slide } = model.parts;
    const loose = smooth(0.12, 0.6, away), rack = smooth(0.34, 0.2, away) * (1 - smooth(0.14, 0.03, away));
    if (mag) mag.position.copy(mag.userData.rest).add(tmp.set(0, -rig.mag[1] * loose * 24, rig.mag[0] * -loose * 24));
    if (slide) slide.position.copy(slide.userData.rest).add(tmp.set(0, 0, rack * rig.travel));
  });

  return (
    <group ref={group} visible={false}>
      <group ref={turn}>
        <primitive object={model.object} />
      </group>
    </group>
  );
}

export function Arsenal3D() {
  return weapons.map((w, i) => <Piece key={w.key} name={w.key} index={i} />);
}
