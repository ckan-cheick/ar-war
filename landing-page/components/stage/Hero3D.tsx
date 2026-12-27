"use client";

import { useFrame, useThree } from "@react-three/fiber";
import { useEffect, useMemo, useRef } from "react";
import * as THREE from "three";
import { useModel, useSheet } from "./models";
import { gun, mix, pointer, rigs, scroll, smooth } from "./state";

const HALF = Math.PI / 2;
const FIRE_INTERVAL = 0.092;
const DRONE_LIFE = 14;

/** Le fusil du haut de page, qui devient le téléphone puis revient à la fin, et le drone qu'il suit. */
export function Hero3D({ onReady }: { onReady: () => void }) {
  const rifle = useModel("rifle", "z");
  const scout = useModel("scout", "x");
  const wing = useModel("scout", "x");
  const flash = useSheet("/fx/flash.webp", 4, 1, 1);
  const aim = useRef<THREE.Group>(null);
  const body = useRef<THREE.Group>(null);
  const muzzle = useRef<THREE.Group>(null);
  const flame = useRef<THREE.Sprite>(null);
  const tracer = useRef<THREE.Mesh>(null);
  const drone = useRef<THREE.Group>(null);
  const partner = useRef<THREE.Group>(null);
  const { viewport } = useThree();
  const sim = useRef({ intro: 0, last: -1, recoil: 0, flash: 0, frame: 0, hits: 0, shake: 0, fall: -1, enter: 0, shot: 0 });
  const tmp = useMemo(() => ({ from: new THREE.Vector3(), to: new THREE.Vector3(), up: new THREE.Vector3(0, 1, 0), dir: new THREE.Vector3() }), []);
  const sounds = useRef<{ shots: HTMLAudioElement[]; down: HTMLAudioElement } | null>(null);

  useEffect(() => {
    gun.ready = true;
    onReady();
    return () => {
      gun.ready = false;
    };
  }, [onReady]);

  const muzzleAt = useMemo(() => {
    const [x, y, z] = rigs.rifle.muzzle;
    return new THREE.Vector3(x, y, z).sub(rifle.center).multiplyScalar(rifle.scale);
  }, [rifle]);

  useFrame(({ clock }, rawDt) => {
    const dt = Math.min(rawDt, 0.05), t = clock.elapsedTime, s = sim.current;
    const { width: vw, height: vh } = viewport;
    const tall = vw / vh < 0.9;
    // Unité de taille : la largeur, bornée par la hauteur pour ne pas toucher le texte.
    const unit = tall ? Math.min(vw, vh * 0.52) : Math.min(vw, vh * 1.6);
    s.intro = Math.min(1, s.intro + dt / 1.5);
    const intro = 1 - Math.pow(1 - s.intro, 4);
    const end = smooth(0.15, 1, scroll.finalIn);
    const inFinal = scroll.finalIn > 0;
    const turn = smooth(0, 0.42, scroll.manifest), melt = smooth(0.42, 0.62, scroll.manifest);

    // ---- drone éclaireur
    const d = drone.current!;
    const leave = inFinal ? 0 : smooth(0.35, 1, scroll.hero);
    s.enter = Math.min(1, s.enter + dt / 1.8);
    const come = 1 - Math.pow(1 - s.enter, 3);
    const home = inFinal
      ? { x: tall ? 0.26 : 0.32, y: mix(0.8, tall ? 0.17 : 0.16, end), s: tall ? 0.26 : 0.13 }
      : { x: (tall ? 0.2 : 0.33) + leave * 0.5, y: (tall ? 0.17 : 0.13) + leave * 0.7 + (1 - come) * 0.7, s: tall ? 0.34 : 0.17 };
    let dx = home.x * vw + Math.sin(t * 0.9) * 0.022 * vw - pointer.x * 0.012 * vw;
    let dy = home.y * vh + Math.sin(t * 1.7) * 0.014 * vh;
    let roll = Math.sin(t * 0.9 + HALF) * -0.12;
    if (s.fall >= 0) {
      s.fall += dt;
      dy -= s.fall * s.fall * 5.5;
      dx += s.fall * 0.7;
      roll += s.fall * 6;
      if (s.fall > 1.6) Object.assign(s, { fall: -1, hits: 0, enter: 0 });
    }
    s.shake = Math.max(0, s.shake - dt * 5);
    d.position.set(dx + Math.sin(t * 71) * s.shake * 0.05, dy + Math.sin(t * 57) * s.shake * 0.05, 0.6);
    d.rotation.set(0.18, Math.PI + (inFinal ? 0.5 : 0.75) + Math.sin(t * 0.6) * 0.15, roll);
    d.scale.setScalar(home.s * unit);
    d.visible = inFinal || scroll.hero < 1;
    const p = partner.current!;
    p.visible = inFinal;
    if (inFinal) {
      p.position.set((tall ? -0.28 : -0.34) * vw + Math.sin(t * 0.8 + 2) * 0.02 * vw, mix(1, tall ? 0.24 : 0.22, end) * vh + Math.sin(t * 1.5 + 1) * 0.014 * vh, -1);
      p.rotation.set(0.15, Math.PI - 0.6, Math.sin(t * 0.8 + 3) * 0.12);
      p.scale.setScalar((tall ? 0.2 : 0.1) * unit);
    }
    for (const m of [scout, wing]) for (let i = 0; i < 4; i++) if (m.parts[`rotor${i}`]) m.parts[`rotor${i}`].rotation.y += dt * (i % 2 ? 38 : -38);

    // ---- fusil
    const a = aim.current!, b = body.current!;
    let x = tall ? 0.02 : 0.07, y = tall ? 0.015 : -0.085, size = tall ? 0.98 : 0.56, yaw = -HALF - 0.42;
    if (inFinal) {
      y = mix(-0.9, tall ? 0.03 : 0, end);
      x = 0;
      size = tall ? 0.94 : 0.5;
      yaw = mix(-HALF - 3.2, -HALF - 0.3, end) + pointer.x * 0.2;
    } else {
      x = mix(x, 0, turn) - (1 - intro) * 0.9;
      y = mix(y, 0.02, Math.max(turn, smooth(0, 1, scroll.hero) * 0.4));
      yaw = mix(yaw + pointer.x * 0.16, -Math.PI, turn) - (1 - intro) * 1.6;
      size = size * (1 - melt);
    }
    a.position.set(x * vw, y * vh + Math.sin(t * 1.1) * 0.008 * vh, 0);
    // Le canon suit le drone, sauf quand l'arme se tourne vers le lecteur.
    const follow = (1 - turn) * intro * (s.fall >= 0 || leave > 0.6 ? 0.4 : 1);
    const want = Math.atan2(dy - a.position.y, Math.max(0.5, dx - a.position.x)) * (tall ? 0.45 : 0.62) * follow;
    a.rotation.z += (want - a.rotation.z) * Math.min(1, dt * 6);
    a.visible = size > 0.004 && (inFinal || scroll.manifest < 0.7);

    // ---- tir (la flamme s'éteint avant le coup suivant, pour rester visible même sur une image lente)
    s.recoil = Math.max(0, s.recoil - dt * 9 * (0.4 + s.recoil));
    s.flash = Math.max(0, s.flash - dt * 17);
    if (gun.trigger && a.visible && t - s.last > FIRE_INTERVAL && s.intro > 0.7) {
      s.last = t;
      s.shot++;
      s.recoil = Math.min(1.6, s.recoil + 0.75);
      s.flash = 1;
      s.frame = Math.floor(Math.random() * 4);
      if (!sounds.current) {
        const make = (n: string, v: number) => Object.assign(new Audio(`/sons/${n}.mp3`), { volume: v });
        sounds.current = { shots: Array.from({ length: 9 }, (_, i) => make(`tir-${(i % 3) + 1}`, 0.35)), down: make("drone", 0.5) };
      }
      const snd = sounds.current.shots[s.shot % 9];
      snd.currentTime = 0;
      void snd.play().catch(() => {});
      if (s.fall < 0 && s.enter > 0.7) {
        s.hits++;
        s.shake = 1;
        if (s.hits >= DRONE_LIFE) {
          s.fall = 0;
          sounds.current.down.currentTime = 0;
          void sounds.current.down.play().catch(() => {});
          window.dispatchEvent(new Event("arwar:drone"));
        }
      }
    }
    b.rotation.set(0, yaw, 0);
    b.position.set(-s.recoil * 0.018 * vw, 0, 0);
    b.scale.setScalar(Math.max(0.0001, size * unit * (1 - (1 - intro) * 0.15)));

    // Le chargeur s'enclenche, puis la culasse claque : l'arme se prépare pendant l'entrée.
    const seat = smooth(0.45, 0.72, s.intro), rack = smooth(0.74, 0.84, s.intro) * (1 - smooth(0.86, 0.95, s.intro));
    const { mag, slide } = rifle.parts;
    if (mag) mag.position.copy(mag.userData.rest).add(tmp.dir.set(0, -(1 - seat) * 26, (1 - seat) * 4));
    if (slide) slide.position.copy(slide.userData.rest).add(tmp.dir.set(0, 0, rack * 4 + (s.flash > 0.5 ? 3 : 0)));

    // ---- flamme et balle traçante
    const f = flame.current!;
    f.visible = s.flash > 0.05;
    if (f.visible) {
      flash.show(0, s.frame);
      f.scale.setScalar(0.26 + s.flash * 0.1);
      f.material.opacity = Math.min(1, s.flash * 1.6);
      f.material.rotation = s.shot * 1.7;
    }
    const tr = tracer.current!;
    tr.visible = s.flash > 0.35 && !inFinal;
    if (tr.visible) {
      muzzle.current!.getWorldPosition(tmp.from);
      tmp.to.copy(d.position);
      tmp.dir.subVectors(tmp.to, tmp.from);
      const len = tmp.dir.length();
      tr.position.copy(tmp.from).addScaledVector(tmp.dir, 0.5);
      tr.quaternion.setFromUnitVectors(tmp.up, tmp.dir.normalize());
      tr.scale.set(1, len * 0.8, 1);
    }
  });

  return (
    <>
      <group ref={aim}>
        <group ref={body}>
          <primitive object={rifle.object} />
          <group ref={muzzle} position={muzzleAt}>
            <sprite ref={flame} visible={false}>
              <spriteMaterial map={flash.maps[0]} transparent depthWrite={false} toneMapped={false} />
            </sprite>
          </group>
        </group>
      </group>
      <mesh ref={tracer} visible={false}>
        <cylinderGeometry args={[0.008, 0.008, 1, 6]} />
        <meshBasicMaterial color="#ffb37a" transparent opacity={0.85} toneMapped={false} />
      </mesh>
      <group ref={drone}>
        <primitive object={scout.object} />
      </group>
      <group ref={partner} visible={false}>
        <primitive object={wing.object} />
      </group>
    </>
  );
}
