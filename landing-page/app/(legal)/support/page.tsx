import type { Metadata } from "next";
import Link from "next/link";
import { Email, LegalPage } from "@/components/Legal";
import { pageMeta } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Support",
  description: "Aide pour AR War : caméra, tirs qui ratent, duel qui ne se connecte pas.",
  path: "/support",
});

export default function Page() {
  return (
    <LegalPage title="Support" lead="Les solutions aux problèmes les plus courants, et comment nous écrire." dated={false}>
      <h2>L&apos;écran reste noir</h2>
      <p>Le jeu a besoin de la caméra. Ouvre Paramètres, Applications, AR War, Autorisations, puis autorise la caméra. Ferme aussi toute autre application qui l&apos;utilise.</p>
      <h2>Mes tirs ne touchent pas</h2>
      <ul>
        <li>Allume la lumière : dans le noir, le jeu ne distingue pas la silhouette.</li>
        <li>Place-toi entre 2 et 6 mètres, avec le corps de ta cible bien visible.</li>
        <li>Active l&apos;aide à la visée dans les réglages du jeu.</li>
      </ul>
      <h2>Le duel ne se connecte pas</h2>
      <ul>
        <li>Mets tous les téléphones sur le même Wi-Fi, ou sur le partage de connexion de l&apos;un d&apos;eux.</li>
        <li>Évite les Wi-Fi d&apos;hôtel, d&apos;école ou d&apos;entreprise : ils empêchent souvent les téléphones de se voir.</li>
        <li>Coupe le VPN, puis relance la recherche de partie.</li>
      </ul>
      <h2>Le jeu est lent</h2>
      <p>Désactive la caméra HD dans les réglages, coupe l&apos;économie d&apos;énergie et laisse le téléphone refroidir.</p>
      <h2>Nous écrire</h2>
      <p>Indique le modèle du téléphone, la version d&apos;Android et ce que tu faisais au moment du problème : <Email />.</p>
      <p>Pour supprimer ta progression, va sur <Link href="/donnees">Effacer mes données</Link>.</p>
    </LegalPage>
  );
}
