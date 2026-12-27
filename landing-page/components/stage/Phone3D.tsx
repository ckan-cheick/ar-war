"use client";

import { useTexture } from "@react-three/drei";
import { useFrame, useThree } from "@react-three/fiber";
import { useMemo, useRef } from "react";
import * as THREE from "three";
import { modes } from "@/lib/game";
import { roundedRect } from "./models";
import { mix, pointer, scroll, smooth, steps } from "./state";

const W = 1, H = 0.482, SCREEN_W = 0.965, SCREEN_H = 0.4455;

/** Le téléphone : il naît du fusil, puis fait un tour complet à chaque mode, l'écran changeant quand on voit son dos. */
export function Phone3D() {
  const maps = useTexture(modes.map((m) => `/ecrans/${m.key}.webp`));
  const group = useRef<THREE.Group>(null);
  const screen = useRef<THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>>(null);
  const { viewport } = useThree();

  const { shell, glass, face, textures } = useMemo(() => {
    const shell = new THREE.ExtrudeGeometry(roundedRect(W - 0.02, H - 0.02, 0.062), { depth: 0.026, bevelEnabled: true, bevelThickness: 0.01, bevelSize: 0.01, bevelSegments: 6, curveSegments: 24 });
    shell.translate(0, 0, -0.018);
    const glass = new THREE.ShapeGeometry(roundedRect(W - 0.012, H - 0.012, 0.064), 24);
    const face = new THREE.ShapeGeometry(roundedRect(SCREEN_W, SCREEN_H, 0.048), 24);
    const pos = face.attributes.position, uv = face.attributes.uv;
    for (let i = 0; i < pos.count; i++) uv.setXY(i, pos.getX(i) / SCREEN_W + 0.5, pos.getY(i) / SCREEN_H + 0.5);
    const textures = maps.map((m) => {
      const t = m.clone();
      t.colorSpace = THREE.SRGBColorSpace;
      t.anisotropy = 8;
      t.needsUpdate = true;
      return t;
    });
    return { shell, glass, face, textures };
  }, [maps]);

  useFrame(({ clock }) => {
    const g = group.current!, { width: vw, height: vh } = viewport, tall = vw / vh < 0.9, t = clock.elapsedTime, unit = tall ? Math.min(vw, vh * 0.62) : vw;
    const born = smooth(0.46, 0.8, scroll.manifest), move = smooth(0.1, 1, scroll.modesIn), out = scroll.arsenalIn;
    g.visible = born > 0.001 && out < 1;
    if (!g.visible) return;
    const at = steps(scroll.modes, modes.length);
    const size = mix(tall ? 0.8 : 0.42, tall ? 0.86 : 0.5, move) * born;
    g.position.set(mix(0, tall ? 0 : 0.2, move) * vw, (mix(0.02, tall ? 0.2 : 0.01, move) + out * 1.1) * vh + Math.sin(t * 1.2) * 0.008 * vh, 0);
    g.rotation.set(
      0.06 - pointer.y * 0.1 + (1 - born) * 0.6,
      (1 - born) * Math.PI + mix(0, tall ? -0.12 : -0.34, move) + at * Math.PI * 2 + pointer.x * 0.16,
      (1 - born) * -HALF_TURN + mix(0, 0.035, move),
    );
    g.scale.setScalar(Math.max(0.0001, size * unit));
    const map = textures[Math.round(at)];
    if (screen.current && screen.current.material.map !== map) screen.current.material.map = map;
  });

  return (
    <group ref={group} visible={false}>
      <mesh geometry={shell}>
        <meshStandardMaterial color="#1b1f24" metalness={0.75} roughness={0.32} />
      </mesh>
      <mesh geometry={glass} position-z={0.0185}>
        <meshStandardMaterial color="#050607" metalness={0.1} roughness={0.12} />
      </mesh>
      <mesh ref={screen} geometry={face} position-z={0.0195}>
        <meshBasicMaterial map={textures[0]} toneMapped={false} />
      </mesh>
      {/* Dos : trois objectifs en ligne. */}
      {[0, 1, 2].map((i) => (
        <group key={i} position={[-0.4 + i * 0.088, 0.16, -0.03]} rotation-x={HALF_TURN}>
          <mesh>
            <cylinderGeometry args={[0.033, 0.033, 0.014, 40]} />
            <meshStandardMaterial color="#0c0e11" metalness={0.8} roughness={0.25} />
          </mesh>
          <mesh position-y={-0.0075}>
            <cylinderGeometry args={[0.022, 0.022, 0.002, 40]} />
            <meshStandardMaterial color="#10202c" metalness={0.4} roughness={0.05} />
          </mesh>
        </group>
      ))}
    </group>
  );
}

const HALF_TURN = Math.PI / 2;
