"use client";

import { useGLTF, useTexture } from "@react-three/drei";
import { useMemo } from "react";
import * as THREE from "three";
import type { WeaponKey } from "@/lib/game";

export type Model = {
  /** Modèle recentré : sa plus grande longueur vaut 1. */
  object: THREE.Group;
  parts: Record<string, THREE.Object3D>;
  /** Décalage et échelle appliqués au modèle d'origine, pour placer un point du modèle dans le repère normalisé. */
  center: THREE.Vector3;
  scale: number;
};

/** Copie un modèle du jeu, le recentre et ramène sa longueur à 1. */
export function useModel(name: WeaponKey | "scout" | "striker" | "heavy", axis: "x" | "z"): Model {
  const { scene } = useGLTF(`/models/${name}.glb`, false);
  return useMemo(() => {
    const inner = scene.clone(true);
    const box = new THREE.Box3().setFromObject(inner);
    const center = box.getCenter(new THREE.Vector3());
    const scale = 1 / (box.max[axis] - box.min[axis]);
    const parts: Record<string, THREE.Object3D> = {};
    inner.traverse((o) => {
      if (o.name) parts[o.name] = o;
      o.userData.rest = o.position.clone();
    });
    inner.position.copy(center).multiplyScalar(-scale);
    inner.scale.setScalar(scale);
    const object = new THREE.Group();
    object.add(inner);
    return { object, parts, center, scale };
  }, [scene, axis]);
}

export function preloadRest() {
  for (const n of ["smg", "shotgun", "sniper", "pistol", "striker", "heavy"]) useGLTF.preload(`/models/${n}.glb`, false);
}

/** Planche d'images du jeu (explosion, flamme) : rend une texture par exemplaire et de quoi choisir la case. */
export function useSheet(url: string, cols: number, rows: number, copies: number) {
  const base = useTexture(url);
  return useMemo(() => {
    const maps = Array.from({ length: copies }, () => {
      const t = base.clone();
      t.colorSpace = THREE.SRGBColorSpace;
      t.repeat.set(1 / cols, 1 / rows);
      t.needsUpdate = true;
      return t;
    });
    const show = (i: number, frame: number) => {
      const f = Math.min(cols * rows - 1, Math.max(0, Math.floor(frame)));
      maps[i].offset.set((f % cols) / cols, 1 - (Math.floor(f / cols) + 1) / rows);
    };
    return { maps, show };
  }, [base, cols, rows, copies]);
}

/** Rectangle arrondi dont les coordonnées de texture couvrent toute la surface. */
export function roundedRect(w: number, h: number, r: number) {
  const s = new THREE.Shape();
  const x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y);
  s.lineTo(x + w - r, y);
  s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0);
  s.lineTo(x + w, y + h - r);
  s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2);
  s.lineTo(x + r, y + h);
  s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI);
  s.lineTo(x, y + r);
  s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5);
  return s;
}

/** Fait tourner les quatre hélices d'un drone, deux dans chaque sens. */
export function spinRotors(model: Model, angle: number) {
  for (let k = 0; k < 4; k++) {
    const r = model.parts[`rotor${k}`];
    if (r) r.rotation.y += k % 2 ? angle : -angle;
  }
}
