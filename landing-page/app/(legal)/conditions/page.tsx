import type { Metadata } from "next";
import Link from "next/link";
import { Email, LegalPage, Value } from "@/components/Legal";
import { pageMeta, site } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Conditions d'utilisation",
  description: "Les règles à accepter pour jouer à AR War.",
  path: "/conditions",
});

export default function Page() {
  return (
    <LegalPage title="Conditions d'utilisation" lead="En installant AR War, tu acceptes ces règles. Elles tiennent en une idée : amuse-toi sans mettre personne en danger.">
      <h2>Le jeu</h2>
      <p>{site.name} est un jeu de tir en réalité augmentée pour Android, édité par <Value of={site.publisher} label="nom de l'éditeur" />. Les armes, les tirs et les dégâts sont virtuels.</p>
      <h2>Ta licence</h2>
      <p>Le jeu est un logiciel libre : son <a href={site.sourceUrl} rel="noreferrer">code source</a> est publié sous licence MIT. Tu peux l&apos;utiliser, le modifier et le redistribuer, à condition de garder les mentions d&apos;auteur et le texte de la licence.</p>
      <h2>Ce que tu t&apos;engages à respecter</h2>
      <ul>
        <li>suivre les <Link href="/securite">règles de sécurité</Link> ;</li>
        <li>ne viser que des personnes qui ont accepté de jouer ;</li>
        <li>ne pas utiliser le jeu pour menacer, harceler ou faire peur ;</li>
        <li>ne pas jouer avec un objet qui ressemble à une vraie arme dans un lieu public ;</li>
        <li>respecter la loi et le règlement des lieux où tu joues.</li>
      </ul>
      <h2>Mineurs</h2>
      <p>Le jeu contient de la violence simulée. L&apos;âge conseillé est celui affiché sur la fiche du jeu dans la boutique. Un mineur doit avoir l&apos;accord d&apos;un parent et jouer sous la surveillance d&apos;un adulte.</p>
      <h2>Responsabilité</h2>
      <p>Le jeu est fourni en l&apos;état. Nous faisons de notre mieux pour qu&apos;il fonctionne bien, sans pouvoir garantir l&apos;absence d&apos;erreurs ni la précision des tirs. Tu restes responsable de ton environnement et de tes gestes pendant la partie. Rien dans ces conditions ne limite les droits que la loi te garantit, ni notre responsabilité lorsqu&apos;elle ne peut pas être exclue.</p>
      <h2>Mises à jour et arrêt</h2>
      <p>Nous pouvons modifier le jeu, corriger des erreurs ou arrêter sa distribution. Tu peux cesser de l&apos;utiliser à tout moment en le désinstallant.</p>
      <h2>Droit applicable</h2>
      <p>Ces conditions suivent le droit du pays de l&apos;éditeur : <Value of={site.country} label="pays" />. Si tu es consommateur, tu gardes la protection de la loi de ton pays de résidence.</p>
      <h2>Contact</h2>
      <p><Email /></p>
    </LegalPage>
  );
}
