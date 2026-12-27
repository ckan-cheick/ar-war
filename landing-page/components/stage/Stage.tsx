"use client";

import { Environment, Lightformer, PerformanceMonitor } from "@react-three/drei";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { Suspense, useCallback, useEffect, useRef, useState } from "react";
import * as THREE from "three";
import { Arsenal3D } from "./Arsenal3D";
import { Footer3D } from "./Footer3D";
import { Hero3D } from "./Hero3D";
import { preloadRest } from "./models";
import { Phone3D } from "./Phone3D";
import { Series3D } from "./Series3D";
import { mix, pointer, scroll, smooth } from "./state";

/** Studio : grandes boîtes à lumière pour dessiner les angles des armes noires, plus dures quand la page passe à la nuit. */
function Studio() {
  const key = useRef<THREE.DirectionalLight>(null);
  const rim = useRef<THREE.DirectionalLight>(null);
  useFrame(({ scene }) => {
    const night = smooth(0.3, 1, scroll.seriesIn) * (1 - smooth(0, 0.3, scroll.finalIn));
    // Au pied de page, la pièce s'éteint : il ne reste que le projecteur du drone.
    const dark = smooth(0.2, 0.6, scroll.footer);
    scene.environmentIntensity = mix(mix(1, 1.45, night), 0.16, dark);
    key.current!.intensity = mix(mix(2.2, 1.7, night), 0.12, dark);
    rim.current!.intensity = mix(mix(0.8, 5, night), 1.1, dark);
  });
  return (
    <>
      <directionalLight ref={key} position={[-3, 6, 6]} />
      <directionalLight ref={rim} position={[5, 3, -5]} color="#ffd2b8" />
      <Environment resolution={256} frames={1}>
        <color attach="background" args={["#8d969d"]} />
        <Lightformer form="rect" intensity={5} position={[0, 6, 1]} rotation-x={Math.PI / 2} scale={[12, 5, 1]} />
        <Lightformer form="rect" intensity={3.5} position={[-7, 1, 3]} rotation-y={Math.PI / 2} scale={[8, 2.4, 1]} />
        <Lightformer form="rect" intensity={3} position={[7, 2, 2]} rotation-y={-Math.PI / 2} scale={[8, 1.6, 1]} color="#ffe6d6" />
        <Lightformer form="rect" intensity={2} position={[0, 0.5, 8]} rotation-y={Math.PI} scale={[9, 0.7, 1]} />
        <Lightformer form="rect" intensity={0.25} position={[0, -6, 0]} rotation-x={-Math.PI / 2} scale={[14, 10, 1]} />
      </Environment>
    </>
  );
}

/** Prépare matières et images des modèles encore cachés, pour qu'aucun n'accroche le défilement en apparaissant. */
function Warmup() {
  const { gl, scene, camera } = useThree();
  useEffect(() => {
    void gl.compileAsync(scene, camera);
    const maps = new Set<THREE.Texture>();
    scene.traverse((o) => {
      const { material } = o as THREE.Mesh;
      for (const m of Array.isArray(material) ? material : [material]) for (const v of Object.values(m ?? {})) if (v instanceof THREE.Texture) maps.add(v);
    });
    // Une image par temps libre : l'entrée du titre reste fluide.
    const queue = [...maps];
    const id = setInterval(() => {
      const next = queue.pop();
      if (next) gl.initTexture(next);
      else clearInterval(id);
    }, 40);
    return () => clearInterval(id);
  }, [gl, scene, camera]);
  return null;
}

/** Netteté de la 3D : au plus 1,75 fois la taille de l'écran, moins si la machine peine. */
const QUALITY = [0.75, 1, 1.35, 1.75];

export default function Stage() {
  const [quality, setQuality] = useState(QUALITY.length - 1);
  const [rest, setRest] = useState(false);
  const [active, setActive] = useState(true);
  const ready = useCallback(() => {
    document.documentElement.dataset.stage = "ready";
    preloadRest();
    setTimeout(() => setRest(true), 600);
  }, []);

  useEffect(() => {
    const move = (e: PointerEvent) => {
      pointer.x = (e.clientX / innerWidth) * 2 - 1;
      pointer.y = (e.clientY / innerHeight) * 2 - 1;
      pointer.moved = e.pointerType === "mouse";
    };
    // Rien à dessiner quand une section opaque couvre toute la scène, ou que l'onglet est caché.
    const check = () => setActive(!document.hidden && !(scroll.visionIn >= 1 && scroll.finalIn <= 0));
    addEventListener("pointermove", move, { passive: true });
    addEventListener("scroll", check, { passive: true });
    document.addEventListener("visibilitychange", check);
    return () => {
      removeEventListener("pointermove", move);
      removeEventListener("scroll", check);
      document.removeEventListener("visibilitychange", check);
    };
  }, []);

  return (
    <Canvas shadows="percentage" aria-hidden="true" tabIndex={-1} style={{ pointerEvents: "none" }} dpr={[0.75, QUALITY[quality]]} camera={{ fov: 26, position: [0, 0, 12] }} gl={{ antialias: true, alpha: true, powerPreference: "high-performance" }} frameloop={active ? "always" : "never"}>
      <PerformanceMonitor bounds={() => [42, 57]} flipflops={3} onDecline={() => setQuality((q) => Math.max(0, q - 1))} onIncline={() => setQuality((q) => Math.min(QUALITY.length - 1, q + 1))} />
      <Studio />
      <Suspense fallback={null}>
        <Hero3D onReady={ready} />
      </Suspense>
      {rest && (
        <Suspense fallback={null}>
          <Phone3D />
          <Arsenal3D />
          <Series3D />
          <Footer3D />
          <Warmup />
        </Suspense>
      )}
    </Canvas>
  );
}
