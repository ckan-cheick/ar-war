"use client";

import { useGLTF } from "@react-three/drei";
import { useFrame, useThree } from "@react-three/fiber";
import { useMemo, useRef } from "react";
import * as THREE from "three";
import { spinRotors, useModel } from "./models";
import { letters, mix, page, pointer, scroll, smooth } from "./state";

/** Largeur du mot dans le modèle, où les capitales mesurent 1. */
const WORD = 4.39;

function floorAlpha() {
  const c = document.createElement("canvas");
  c.width = c.height = 128;
  const g = c.getContext("2d")!;
  const r = g.createRadialGradient(64, 64, 0, 64, 64, 64);
  r.addColorStop(0, "#fff");
  r.addColorStop(0.55, "#999");
  r.addColorStop(1, "#000");
  g.fillStyle = r;
  g.fillRect(0, 0, 128, 128);
  return new THREE.CanvasTexture(c);
}

/** Faisceau du projecteur : un cône qui s'efface vers le sol et sur ses bords. */
const beamShader = {
  uniforms: { power: { value: 0 } },
  vertexShader: `varying float vH; varying float vEdge;
    void main(){ vH = uv.y; vec4 p = modelViewMatrix * vec4(position,1.); vEdge = abs(dot(normalize(normalMatrix*normal), normalize(-p.xyz))); gl_Position = projectionMatrix * p; }`,
  fragmentShader: `uniform float power; varying float vH; varying float vEdge;
    void main(){ gl_FragColor = vec4(1., .93, .84, power * pow(vEdge, 2.2) * mix(.05, .5, vH * vH)); }`,
};

/** AR WAR en grandes lettres, la nuit, éclairées par le projecteur d'un drone qui suit la souris. */
export function Footer3D() {
  const { scene } = useGLTF("/models/lettres.glb", false);
  const drone = useModel("scout", "x");
  const word = useRef<THREE.Group>(null);
  const flyer = useRef<THREE.Group>(null);
  const lamp = useRef<THREE.SpotLight>(null);
  const beam = useRef<THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>>(null);
  const floor = useRef<THREE.Mesh>(null);
  const alpha = useMemo(() => floorAlpha(), []);
  const target = useMemo(() => new THREE.Object3D(), []);
  const beamMaterial = useMemo(() => new THREE.ShaderMaterial({ ...beamShader, uniforms: { power: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide }), []);
  const { viewport } = useThree();

  const glyphs = useMemo(() => {
    const paint = new THREE.MeshStandardMaterial({ color: "#d3d9dd", roughness: 0.5, metalness: 0.05 });
    return ["l0", "l1", "l2", "l3", "l4"].map((name) => {
      const node = scene.getObjectByName(name)!.clone(true);
      node.traverse((o) => {
        if (o instanceof THREE.Mesh) {
          o.material = paint;
          o.castShadow = o.receiveShadow = true;
        }
      });
      // Le nœud peut porter une échelle de compression : on le garde intact dans un groupe à animer.
      const home = new THREE.Box3().setFromObject(node).getCenter(new THREE.Vector3()).x;
      const holder = new THREE.Group();
      node.position.x -= home;
      holder.add(node);
      return { holder, home };
    });
  }, [scene]);

  const sim = useRef({ frames: 0, dropped: false, x: 0, bodies: glyphs.map(() => ({ y: 3, v: 0, wait: 0, a: 0, w: 0 })) });
  const tmp = useMemo(() => ({ dir: new THREE.Vector3(), up: new THREE.Vector3(0, -1, 0) }), []);

  useFrame(({ clock }, rawDt) => {
    const s = sim.current, warm = s.frames++ < 3, on = warm || scroll.footer > 0.02, light = lamp.current!;
    word.current!.visible = flyer.current!.visible = beam.current!.visible = floor.current!.visible = on;
    // Les trois premières images dessinent tout hors de l'écran : rien à préparer quand on arrive en bas.
    // Les ombres ne sont recalculées que lorsque le pied de page est à l'écran.
    light.shadow.autoUpdate = on;
    if (!on) {
      light.intensity = 0;
      s.dropped = false;
      return;
    }
    const dt = Math.min(rawDt, 0.04), t = clock.elapsedTime, { width: vw, height: vh } = viewport, tall = vw / vh < 0.9;
    const h = Math.min(((tall ? 0.9 : 0.8) * vw) / WORD, vh * 0.31);
    const ground = -vh * (0.5 - (tall ? 0.1 : 0.085)) - (1 - scroll.footer) * page.footer * vh;
    const lit = smooth(0.35, 0.75, scroll.footer);

    // ---- lettres : elles tombent une à une, rebondissent, et sautent quand on clique dessus
    if (!s.dropped && scroll.footer > 0.6) {
      s.dropped = true;
      s.bodies.forEach((b, i) => Object.assign(b, { y: 2.6, v: 0, wait: i * 0.11, a: (i % 2 ? 1 : -1) * 0.5, w: 0 }));
    }
    if (scroll.footer < 0.3) s.dropped = false;
    if (letters.kick !== null) {
      const at = (letters.kick * vw) / 2 / h;
      const i = glyphs.reduce((best, g, n) => (Math.abs(g.home - at) < Math.abs(glyphs[best].home - at) ? n : best), 0);
      if (s.bodies[i].y < 0.6) Object.assign(s.bodies[i], { v: 3.6, w: at < glyphs[i].home ? 5.2 : -5.2 });
      letters.kick = null;
    }
    word.current!.position.set(0, ground, 0);
    word.current!.scale.setScalar(h);
    glyphs.forEach((g, i) => {
      const b = s.bodies[i];
      if (!s.dropped) b.y = 2.6;
      else if ((b.wait -= dt) <= 0) {
        b.v -= dt * 11;
        b.y += b.v * dt;
        if (b.y < 0) {
          b.y = 0;
          b.v = b.v < -0.9 ? -b.v * 0.3 : 0;
        }
        // Tour complet en l'air, puis retour face au lecteur, légèrement tournée vers la lumière.
        b.a += b.w * dt;
        if (b.y < 0.02) {
          b.w = 0;
          const rest = Math.round(b.a / (Math.PI * 2)) * Math.PI * 2 + (s.x / h - g.home) * 0.05;
          b.a += (rest - b.a) * (1 - Math.exp(-dt * 9));
        }
      }
      g.holder.position.set(g.home, b.y, 0);
      g.holder.rotation.y = b.a;
      g.holder.visible = warm || b.y < 2.5;
    });

    // ---- le drone et son projecteur
    const sweep = Math.sin(t * 0.55) * 0.34, wantX = (pointer.moved ? pointer.x * 0.44 : sweep) * vw;
    const before = s.x;
    s.x += (wantX - s.x) * (1 - Math.exp(-dt * 3.2));
    const speed = (s.x - before) / Math.max(dt, 0.001), y = ground + h * (tall ? 1.95 : 1.62) + Math.sin(t * 1.7) * 0.05, z = h * 1.5;
    const f = flyer.current!;
    f.position.set(s.x, y + (1 - lit) * vh * 0.4, z);
    f.rotation.set(0.28, Math.PI + s.x * -0.05, THREE.MathUtils.clamp(speed * -0.05, -0.45, 0.45));
    f.scale.setScalar(h * (tall ? 0.8 : 0.5));
    spinRotors(drone, dt * 38);
    target.position.set(s.x * 0.94, ground + h * 0.3, 0);
    light.position.copy(f.position).setY(f.position.y - h * 0.1);
    light.intensity = lit * 13;
    light.distance = 0;
    tmp.dir.subVectors(target.position, light.position);
    const len = tmp.dir.length() * 1.25, c = beam.current!;
    c.position.copy(light.position).addScaledVector(tmp.dir.normalize(), len / 2);
    c.quaternion.setFromUnitVectors(tmp.up, tmp.dir);
    c.scale.set(len * 0.42, len, len * 0.42);
    c.material.uniforms.power.value = lit * 0.34;
    floor.current!.position.set(0, ground, h * 0.4);
    floor.current!.scale.set(mix(vw, vw * 1.25, 0.5), h * 5, 1);
  });

  return (
    <>
      <group ref={word} visible={false}>
        {glyphs.map((g, i) => <primitive key={i} object={g.holder} />)}
      </group>
      <group ref={flyer} visible={false}>
        <primitive object={drone.object} />
      </group>
      <primitive object={target} />
      <spotLight ref={lamp} target={target} color="#ffeedd" intensity={0} angle={0.42} penumbra={0.7} decay={0} castShadow shadow-mapSize={[1024, 1024]} shadow-bias={-0.0008} shadow-normalBias={0.02} shadow-camera-near={0.5} shadow-camera-far={14} />
      <mesh ref={beam} material={beamMaterial} visible={false}>
        <cylinderGeometry args={[0.03, 1, 1, 48, 1, true]} />
      </mesh>
      <mesh ref={floor} rotation-x={-Math.PI / 2} receiveShadow visible={false}>
        <planeGeometry />
        <meshStandardMaterial color="#3a444b" roughness={1} transparent alphaMap={alpha} envMapIntensity={0} depthWrite={false} />
      </mesh>
    </>
  );
}
