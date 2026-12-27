import type { WeaponKey } from "@/lib/game";

/**
 * Avancement du défilement dans chaque section, écrit par ScrollTrigger et lu à chaque image par la scène 3D.
 * Un simple objet : aucune mise à jour React pendant le défilement.
 */
export const scroll = {
  /** 0 → 1 pendant que la section sort par le haut. */
  hero: 0,
  /** Sections épinglées : 0 → 1 du début à la fin de l'épinglage. */
  manifest: 0,
  modes: 0,
  arsenal: 0,
  series: 0,
  /** 0 → 1 pendant que la section entre par le bas. */
  manifestIn: 0,
  modesIn: 0,
  arsenalIn: 0,
  seriesIn: 0,
  visionIn: 0,
  finalIn: 0,
  /** 0 → 1 pendant que le pied de page entre par le bas. */
  footer: 0,
};

/** Hauteur du pied de page, en hauteurs d'écran : la 3D défile avec lui. */
export const page = { footer: 1 };

export type ScrollKey = keyof typeof scroll;

/**
 * Tir du héros : la page écrit, la scène lit. `manual` : la souris vise. Sinon (doigt, clavier) l'arme suit le drone le plus proche.
 */
export const gun = { trigger: false, ready: false, manual: false };

export const pointer = { x: 0, y: 0, moved: false };

/** Lettre du pied de page à faire sauter : position du clic, de -1 à 1, ou null. */
export const letters: { kick: number | null } = { kick: null };

export const smooth = (a: number, b: number, t: number) => {
  const x = Math.min(1, Math.max(0, (t - a) / (b - a)));
  return x * x * (3 - 2 * x);
};
export const mix = (a: number, b: number, t: number) => a + (b - a) * t;

/** Position dans une suite de `n` étapes : un palier sur chacune, un passage rapide entre deux. */
export const steps = (t: number, n: number, hold = 0.62) => {
  let v = 0;
  for (let i = 1; i < n; i++) {
    const c = i / n, w = ((1 - hold) / n) * 0.9;
    v += smooth(c - w / 2, c + w / 2, t);
  }
  return v;
};
export const stepIndex = (t: number, n: number) => Math.min(n - 1, Math.floor(t * n));

/** Longueur réelle, bouche du canon et réglages d'affichage de chaque arme (unités du modèle : le centimètre). */
export const rigs: Record<WeaponKey, { size: number; muzzle: [number, number, number]; mag: [number, number]; travel: number }> = {
  rifle: { size: 1, muzzle: [0, -0.1, -61], mag: [-0.12, 1], travel: 4 },
  smg: { size: 0.86, muzzle: [0, -0.2, -44], mag: [-0.08, 1], travel: 3 },
  shotgun: { size: 1, muzzle: [0, 0.75, -65], mag: [-0.06, 1], travel: 7 },
  sniper: { size: 1.12, muzzle: [0, 0.4, -87], mag: [-0.04, 1], travel: 5 },
  pistol: { size: 0.5, muzzle: [0, 0.25, -19.6], mag: [-0.18, 1], travel: 2.6 },
};
