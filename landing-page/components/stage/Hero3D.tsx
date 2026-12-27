"use client";

import { useFrame, useThree } from "@react-three/fiber";
import { useEffect, useMemo, useRef } from "react";
import * as THREE from "three";
import { spinRotors, useModel, useSheet } from "./models";
import { gun, mix, page, pointer, rigs, scroll, smooth } from "./state";

const HALF = Math.PI / 2;
const CAMERA = 12;
/** Le mur du salon, derrière les drones : c'est là que finissent les balles perdues. */
const WALL = -9;
const FIRE_INTERVAL = 0.092;
const DRONE_LIFE = 4;
const HOLES = 16, SHELLS = 14, BLASTS = 2;

/** Vol de chaque drone, en part d'écran : écran large puis écran en hauteur. */
const FLIGHTS = [
  { wide: [0.3, 0.17], tall: [0.17, 0.0], z: -2.5, speed: 0.9, yaw: 0.7 },
  { wide: [0.17, 0.29], tall: [-0.25, -0.05], z: -7, speed: 0.7, yaw: -0.5 },
  { wide: [0.41, 0.02], tall: [0.3, -0.13], z: -5, speed: 1.15, yaw: 0.35 },
];

type Drone = { life: number; enter: number; fall: number; shake: number; x: number; y: number; r: number; blast: number };
type Shell = { life: number; v: THREE.Vector3; spin: number };

/** Petit trou de balle : cœur noir, bord effrité clair. */
function holeTexture() {
  const c = document.createElement("canvas");
  c.width = c.height = 64;
  const g = c.getContext("2d")!;
  const r = g.createRadialGradient(32, 32, 0, 32, 32, 31);
  r.addColorStop(0, "rgba(12,14,16,1)");
  r.addColorStop(0.3, "rgba(18,20,23,.95)");
  r.addColorStop(0.42, "rgba(120,126,132,.7)");
  r.addColorStop(0.7, "rgba(150,156,162,.25)");
  r.addColorStop(1, "rgba(150,156,162,0)");
  g.fillStyle = r;
  g.fillRect(0, 0, 64, 64);
  return new THREE.CanvasTexture(c);
}

/** L'arme en main du haut de page, qui se met de profil puis devient le téléphone, et revient à la fin. Et les drones à abattre. */
export function Hero3D({ onReady }: { onReady: () => void }) {
  const rifle = useModel("rifle", "z");
  const scouts = [useModel("scout", "x"), useModel("scout", "x"), useModel("scout", "x")];
  const flash = useSheet("/fx/flash.webp", 4, 1, 1);
  const boom = useSheet("/fx/explosion.webp", 5, 4, BLASTS);
  const hole = useMemo(() => holeTexture(), []);
  const aim = useRef<THREE.Group>(null);
  const kick = useRef<THREE.Group>(null);
  const muzzle = useRef<THREE.Group>(null);
  const port = useRef<THREE.Group>(null);
  const flame = useRef<THREE.Sprite>(null);
  const tracer = useRef<THREE.Mesh>(null);
  const drones = useRef<(THREE.Group | null)[]>([]);
  const holes = useRef<(THREE.Sprite | null)[]>([]);
  const blasts = useRef<(THREE.Sprite | null)[]>([]);
  const shells = useRef<THREE.InstancedMesh>(null);
  const { viewport } = useThree();

  const sim = useRef({
    time: 0, intro: 0, last: -1, recoil: 0, flash: 0, frame: 0, shot: 0, hit: -1, target: 0, nextBlast: 0,
    drones: FLIGHTS.map((_, i): Drone => ({ life: DRONE_LIFE, enter: -0.35 * i, fall: -1, shake: 0, x: 0, y: 0, r: 0, blast: -1 })),
    holes: Array.from({ length: HOLES }, () => 0),
    blasts: Array.from({ length: BLASTS }, () => 1),
    shells: Array.from({ length: SHELLS }, (): Shell => ({ life: 0, v: new THREE.Vector3(), spin: 0 })),
    shellAt: Array.from({ length: SHELLS }, () => new THREE.Vector3()),
  });
  const tmp = useMemo(() => ({
    aim: new THREE.Vector3(1.5, 0.6, -4), want: new THREE.Vector3(), from: new THREE.Vector3(), dir: new THREE.Vector3(), pos: new THREE.Vector3(), side: new THREE.Vector3(),
    up: new THREE.Vector3(0, 1, 0), forward: new THREE.Vector3(0, 0, -1), qa: new THREE.Quaternion(), qb: new THREE.Quaternion(), e: new THREE.Euler(0, 0, 0, "YXZ"), m: new THREE.Matrix4(), s: new THREE.Vector3(),
  }), []);
  const sounds = useRef<{ shots: HTMLAudioElement[]; down: HTMLAudioElement } | null>(null);

  useEffect(() => {
    gun.ready = true;
    onReady();
    return () => {
      gun.ready = false;
    };
  }, [onReady]);

  const spots = useMemo(() => {
    const place = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z).sub(rifle.center).multiplyScalar(rifle.scale);
    return { muzzle: place(...rigs.rifle.muzzle), port: place(2.5, 2, -4) };
  }, [rifle]);

  useFrame((_, rawDt) => {
    // Horloge propre à l'arme : celle de la scène repart à zéro après chaque pause, ce qui bloquait le tir.
    const s = sim.current, dt = Math.min(rawDt, 0.05), t = (s.time += dt);
    const { width: vw, height: vh } = viewport;
    const tall = vw / vh < 0.9, inFinal = scroll.finalIn > 0, inHero = scroll.hero < 1 && !inFinal;
    const unit = tall ? Math.min(vw, vh * 0.52) : Math.min(vw, vh * 1.6);
    s.intro = Math.min(1, s.intro + dt / 1.4);
    const intro = 1 - Math.pow(1 - s.intro, 4);
    const end = smooth(0.15, 1, scroll.finalIn), gone = scroll.footer * page.footer * vh;

    // ---- drones : dans le salon, puis deux d'entre eux encadrent l'arme à la fin
    scouts.forEach((model, i) => {
      const g = drones.current[i]!, d = s.drones[i], f = FLIGHTS[i];
      if (inFinal) {
        g.visible = i < 2;
        if (i > 1) return;
        const right = i === 0;
        g.position.set((right ? (tall ? 0.26 : 0.32) : tall ? -0.28 : -0.34) * vw + Math.sin(t * 0.85 + i * 2) * 0.02 * vw, mix(0.9, tall ? 0.2 : 0.18, end) * vh + Math.sin(t * 1.6 + i) * 0.014 * vh + gone, right ? 0.4 : -1);
        g.rotation.set(0.16, Math.PI + (right ? 0.5 : -0.6), Math.sin(t * 0.85 + i * 3) * 0.12);
        g.scale.setScalar((right ? (tall ? 0.26 : 0.13) : tall ? 0.2 : 0.1) * unit);
      } else {
        g.visible = inHero;
        if (!inHero) return;
        d.enter = Math.min(1, d.enter + dt / 1.6);
        const come = 1 - Math.pow(1 - Math.max(0, d.enter), 3), far = (CAMERA - f.z) / CAMERA;
        const [hx, hy] = tall ? f.tall : f.wide, w = t * f.speed + i * 2.3;
        const px = hx + Math.sin(w) * (tall ? 0.07 : 0.045) + (1 - come) * 0.6, py = hy + Math.sin(w * 1.7) * 0.03 + (1 - come) * (tall ? 0 : 0.25) + scroll.hero * 1.1;
        let fallY = 0, roll = Math.cos(w) * -0.16;
        if (d.fall >= 0) {
          d.fall += dt;
          fallY = d.fall * d.fall * 7;
          roll += d.fall * 5;
          if (d.fall > 1.5) Object.assign(d, { fall: -1, life: DRONE_LIFE, enter: -0.2 });
        }
        d.shake = Math.max(0, d.shake - dt * 6);
        g.position.set(px * vw * far + Math.sin(t * 71) * d.shake * 0.05, py * vh * far - fallY + Math.sin(t * 57) * d.shake * 0.05, f.z);
        g.rotation.set(0.2 + d.shake * 0.12, Math.PI + f.yaw + Math.sin(w * 0.6) * 0.3, roll);
        const size = (tall ? 0.3 : 0.15) * unit;
        g.scale.setScalar(size);
        // Position et rayon vus à l'écran, pour savoir si le viseur est dessus.
        d.x = g.position.x / far;
        d.y = g.position.y / far;
        d.r = (size / far) * 0.52;
      }
      spinRotors(model, dt * 38);
    });

    // ---- où l'on vise : la souris, ou le drone le plus proche du viseur
    const alive = (i: number) => s.drones[i].fall < 0 && s.drones[i].enter > 0.45;
    const manual = gun.manual && pointer.moved;
    if (!alive(s.target)) s.target = Math.max(0, s.drones.findIndex((_, i) => alive(i)));
    let over = -1;
    if (manual) {
      const mx = (pointer.x * vw) / 2, my = (-pointer.y * vh) / 2;
      s.drones.forEach((d, i) => {
        if (alive(i) && Math.abs(d.x - mx) < d.r && Math.abs(d.y - my) < d.r * 0.62) over = i;
      });
      const z = over >= 0 ? FLIGHTS[over].z : WALL, far = (CAMERA - z) / CAMERA;
      tmp.want.set(mx * far, my * far, z);
    } else {
      if (alive(s.target)) {
        over = s.target;
        tmp.want.copy(drones.current[over]!.position);
      } else {
        // Plus aucun drone en l'air : l'arme revient au milieu de la pièce, sans suivre l'épave.
        const far = (CAMERA - WALL) / CAMERA;
        tmp.want.set((tall ? 0.03 : 0.24) * vw * far, (tall ? -0.02 : 0.14) * vh * far, WALL);
      }
    }
    tmp.aim.lerp(tmp.want, 1 - Math.exp(-dt * (manual ? 20 : 8)));

    // ---- l'arme : en main (vue de joueur), puis de profil pour la suite de la page
    const a = aim.current!, k = kick.current!;
    const turn = smooth(0, 0.42, scroll.manifest), melt = smooth(0.42, 0.62, scroll.manifest);
    const profile = inFinal ? 1 : smooth(0.12, 0.92, scroll.hero);
    // En main : tout près de la caméra, en bas à droite, le canon vers la cible.
    const near = (CAMERA - 8.6) / CAMERA, sway = Math.sin(t * 1.3) * 0.006;
    tmp.pos.set((tall ? 0.03 : 0.2) * vw * near + pointer.x * 0.03 * vw * near, ((tall ? -0.47 : -0.5) + sway - (1 - intro) * 0.6) * vh * near, 8.6);
    tmp.dir.subVectors(tmp.aim, tmp.pos).normalize();
    tmp.e.set(Math.asin(tmp.dir.y), Math.atan2(-tmp.dir.x, -tmp.dir.z), 0);
    tmp.qa.setFromEuler(tmp.e);
    const heldSize = (tall ? 0.7 : 0.56) * Math.min(vh * 1.05, unit);
    // De profil.
    let sideSize = (tall ? 0.98 : 0.54) * unit, sideYaw = -HALF - 0.42, sideY = 0.02 * vh;
    if (inFinal) {
      sideY = mix(-0.9, tall ? 0.03 : 0, end) * vh + gone;
      sideSize = (tall ? 0.94 : 0.5) * unit;
      sideYaw = mix(-HALF - 3.2, -HALF - 0.3, end) + pointer.x * 0.2;
    } else {
      sideYaw = mix(sideYaw + pointer.x * 0.16, -Math.PI, turn);
      sideSize *= 1 - melt;
    }
    tmp.side.set(0, sideY + Math.sin(t * 1.1) * 0.008 * vh, 0);
    tmp.e.set(0, sideYaw, 0);
    tmp.qb.setFromEuler(tmp.e);
    a.position.lerpVectors(tmp.pos, tmp.side, profile);
    a.quaternion.slerpQuaternions(tmp.qa, tmp.qb, profile);
    const size = mix(heldSize, sideSize, profile);
    a.scale.setScalar(Math.max(0.0001, size));
    a.visible = size > 0.004 && (inFinal || scroll.manifest < 0.7) && scroll.footer < 1;

    // ---- tir (la flamme s'éteint avant le coup suivant, pour rester visible même sur une image lente)
    s.recoil = Math.max(0, s.recoil - dt * 9 * (0.4 + s.recoil));
    s.flash = Math.max(0, s.flash - dt * 17);
    if (gun.trigger && inHero && scroll.hero < 0.6 && t - s.last > FIRE_INTERVAL && s.intro > 0.7) {
      s.last = t;
      s.shot++;
      s.recoil = Math.min(1.5, s.recoil + 0.7);
      s.flash = 1;
      s.frame = Math.floor(Math.random() * 4);
      s.hit = over;
      if (!sounds.current) {
        const make = (n: string, v: number) => Object.assign(new Audio(`/sons/${n}.mp3`), { volume: v });
        sounds.current = { shots: Array.from({ length: 9 }, (_, i) => make(`tir-${(i % 3) + 1}`, 0.35)), down: make("drone", 0.5) };
      }
      const snd = sounds.current.shots[s.shot % 9];
      snd.currentTime = 0;
      void snd.play().catch(() => {});

      // Douille éjectée à droite.
      const n = s.shot % SHELLS, shell = s.shells[n];
      port.current!.getWorldPosition(s.shellAt[n]);
      shell.life = 1;
      shell.v.set(1.5 + Math.random() * 0.7, 1.7 + Math.random() * 0.8, 0.2 - Math.random() * 0.5);
      shell.spin = Math.random() * 6;

      if (over >= 0) {
        const d = s.drones[over];
        d.shake = 1;
        if (--d.life <= 0) {
          d.fall = 0;
          const b = s.nextBlast++ % BLASTS;
          s.blasts[b] = 0;
          blasts.current[b]!.position.copy(drones.current[over]!.position).setZ(FLIGHTS[over].z + 0.8);
          sounds.current.down.currentTime = 0;
          void sounds.current.down.play().catch(() => {});
          window.dispatchEvent(new Event("arwar:drone"));
        }
      } else {
        const h = s.shot % HOLES;
        s.holes[h] = 1;
        holes.current[h]!.position.set(tmp.aim.x + (Math.random() - 0.5) * 0.12, tmp.aim.y + (Math.random() - 0.5) * 0.12, WALL);
      }
    }
    k.position.set(0, s.recoil * 0.006, s.recoil * 0.03);
    k.rotation.x = s.recoil * 0.022;

    // L'arme se prépare à l'entrée : le chargeur s'enclenche, la culasse claque.
    const seat = smooth(0.45, 0.72, s.intro), rack = smooth(0.74, 0.84, s.intro) * (1 - smooth(0.86, 0.95, s.intro));
    const { mag, slide } = rifle.parts;
    if (mag) mag.position.copy(mag.userData.rest).add(tmp.dir.set(0, -(1 - seat) * 26, (1 - seat) * 4));
    if (slide) slide.position.copy(slide.userData.rest).add(tmp.dir.set(0, 0, rack * 4 + (s.flash > 0.5 ? 3 : 0)));

    // ---- effets
    const f = flame.current!;
    f.visible = s.flash > 0.05;
    if (f.visible) {
      flash.show(0, s.frame);
      f.scale.setScalar(0.3 + s.flash * 0.12);
      f.material.opacity = Math.min(1, s.flash * 1.6);
      f.material.rotation = s.shot * 1.7;
    }
    const tr = tracer.current!;
    tr.visible = s.flash > 0.3;
    if (tr.visible) {
      a.updateWorldMatrix(true, true);
      muzzle.current!.getWorldPosition(tmp.from);
      tmp.dir.subVectors(s.hit >= 0 ? drones.current[s.hit]!.position : tmp.aim, tmp.from);
      const len = tmp.dir.length();
      tr.position.copy(tmp.from).addScaledVector(tmp.dir, 0.55);
      tr.quaternion.setFromUnitVectors(tmp.up, tmp.dir.normalize());
      tr.scale.set(1, len * 0.7, 1);
    }
    for (let i = 0; i < HOLES; i++) {
      const h = holes.current[i]!;
      s.holes[i] = Math.max(0, s.holes[i] - dt / 2.4);
      h.visible = s.holes[i] > 0 && inHero && scroll.hero < 0.05;
      if (h.visible) h.material.opacity = Math.min(1, s.holes[i] * 3);
    }
    for (let i = 0; i < BLASTS; i++) {
      const b = blasts.current[i]!;
      s.blasts[i] = Math.min(1, s.blasts[i] + dt / 0.75);
      b.visible = s.blasts[i] < 1 && inHero;
      if (b.visible) {
        boom.show(i, s.blasts[i] * 19);
        b.scale.setScalar(unit * (tall ? 0.5 : 0.3) * (0.8 + s.blasts[i] * 0.5));
      }
    }
    const mesh = shells.current!;
    let any = false;
    for (let i = 0; i < SHELLS; i++) {
      const c = s.shells[i];
      if (c.life > 0) {
        any = true;
        c.life -= dt / 1.1;
        c.v.y -= dt * 6.5;
        s.shellAt[i].addScaledVector(c.v, dt);
      }
      tmp.e.set(c.spin + t * 16, c.spin * 2 + t * 11, 0);
      tmp.m.compose(s.shellAt[i], tmp.qa.setFromEuler(tmp.e), tmp.s.setScalar(c.life > 0 ? 1 : 0));
      mesh.setMatrixAt(i, tmp.m);
    }
    mesh.visible = any;
    mesh.instanceMatrix.needsUpdate = true;
  });

  return (
    <>
      <group ref={aim}>
        <group ref={kick}>
          <primitive object={rifle.object} />
          <group ref={port} position={spots.port} />
          <group ref={muzzle} position={spots.muzzle}>
            <sprite ref={flame} visible={false}>
              <spriteMaterial map={flash.maps[0]} transparent depthWrite={false} toneMapped={false} />
            </sprite>
          </group>
        </group>
      </group>
      <mesh ref={tracer} visible={false}>
        <cylinderGeometry args={[0.012, 0.006, 1, 6]} />
        <meshBasicMaterial color="#ff9a55" transparent opacity={0.9} toneMapped={false} />
      </mesh>
      <instancedMesh ref={shells} args={[undefined, undefined, SHELLS]} frustumCulled={false} visible={false}>
        <cylinderGeometry args={[0.012, 0.014, 0.075, 10]} />
        <meshStandardMaterial color="#d9a04a" metalness={1} roughness={0.28} />
      </instancedMesh>
      {scouts.map((m, i) => (
        <group key={i} ref={(el) => void (drones.current[i] = el)}>
          <primitive object={m.object} />
        </group>
      ))}
      {Array.from({ length: HOLES }, (_, i) => (
        <sprite key={i} ref={(el) => void (holes.current[i] = el)} scale={0.24} visible={false}>
          <spriteMaterial map={hole} transparent depthWrite={false} toneMapped={false} />
        </sprite>
      ))}
      {boom.maps.map((map, i) => (
        <sprite key={i} ref={(el) => void (blasts.current[i] = el)} visible={false}>
          <spriteMaterial map={map} transparent depthWrite={false} toneMapped={false} />
        </sprite>
      ))}
    </>
  );
}
