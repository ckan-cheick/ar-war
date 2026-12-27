/** Données reprises du code du jeu (weapon_spec.dart, streak.dart). */
export type WeaponKey = "pistol" | "rifle" | "sniper" | "shotgun" | "smg";

export const weapons: {
  key: WeaponKey;
  code: string;
  name: string;
  kind: string;
  line: string;
  damage: string;
  rate: number;
  magazine: number;
  range: number;
}[] = [
  { key: "rifle", code: "KR-7", name: "Harmattan", kind: "Fusil d'assaut", line: "Polyvalent. Tir automatique et viseur point rouge.", damage: "28", rate: 652, magazine: 30, range: 18 },
  { key: "smg", code: "MX-9", name: "Mamba", kind: "Mitraillette", line: "La cadence la plus rapide du jeu. Reste près de ta cible.", damage: "20", rate: 882, magazine: 32, range: 9 },
  { key: "shotgun", code: "SG-12", name: "Baobab", kind: "Fusil à pompe", line: "Huit plombs par cartouche. Terrible à moins de quatre mètres.", damage: "8 × 26", rate: 73, magazine: 7, range: 3 },
  { key: "sniper", code: "LR-50", name: "Faucon", kind: "Fusil de précision", line: "Une lunette ×3, cinq balles, aucune excuse.", damage: "160", rate: 52, magazine: 5, range: 60 },
  { key: "pistol", code: "P-17", name: "Sahel", kind: "Pistolet", line: "Toujours sur toi. C'est la visée la plus rapide.", damage: "25", rate: 429, magazine: 17, range: 10 },
];

export const modes = [
  { key: "survie", name: "Survie", title: "Des drones entrent chez toi", text: "Ils arrivent par vagues, de plus en plus coriaces. Tu te retournes, tu les cherches, tu tiens le plus longtemps possible.", fact: "1 joueur" },
  { key: "cible", name: "Cible libre", title: "Un ami suffit", text: "Le jeu repère la personne dans l'image et lui donne 500 points de vie. La tête fait plus mal que le corps. Tu as trois minutes.", fact: "1 téléphone" },
  { key: "duel", name: "Duel réel", title: "Chacun son téléphone", text: "Tu touches ton adversaire, son téléphone vibre et son écran rougit. Il tombe, puis revient cinq secondes plus tard.", fact: "2 à 8 joueurs, même Wi-Fi" },
] as const;

export const streaks = [
  { count: 3, name: "Drone", text: "Un drone attaque ton adversaire sur son écran, dans sa pièce. Il a 25 secondes pour l'abattre." },
  { count: 5, name: "Brouillage", text: "Son écran se couvre de parasites pendant 6 secondes. Plus de santé, plus de munitions affichées." },
  { count: 7, name: "Frappe aérienne", text: "Une alarme, puis cinq bombes. Il doit pointer son téléphone vers le sol pour survivre." },
] as const;

export const visions = [
  { key: "normale", name: "Normale" },
  { key: "nocturne", name: "Nocturne" },
  { key: "thermique", name: "Thermique" },
] as const;

export const questions = [
  { q: "Faut-il une connexion internet ?", a: "Non. La Survie et la Cible libre se jouent hors ligne. Le Duel réel demande seulement que les téléphones soient sur le même Wi-Fi, ou sur le partage de connexion de l'un d'eux." },
  { q: "Sur quels téléphones ça marche ?", a: "Sur Android 7 ou plus récent, avec une caméra arrière. Le jeu fonctionne aussi sans gyroscope : il suit alors tes mouvements grâce à l'image." },
  { q: "Est-ce que le jeu me filme ?", a: "Non. Les images de la caméra sont analysées sur ton téléphone, au moment où tu joues. Elles ne sont ni enregistrées ni envoyées." },
  { q: "Faut-il créer un compte ?", a: "Non. Tu choisis un nom de joueur et tu joues. Ta progression reste sur ton téléphone." },
  { q: "Où jouer ?", a: "Dans un endroit bien éclairé et dégagé, à une distance de 2 à 6 mètres de ta cible. Jamais près d'une route, d'un escalier ou du vide." },
] as const;
