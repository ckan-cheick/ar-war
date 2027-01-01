import type { Metadata } from "next";
import { Email, LegalPage } from "@/components/Legal";
import { pageMeta } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Effacer mes données",
  description: "Comment supprimer toutes les données d'AR War de ton téléphone.",
  path: "/donnees",
});

export default function Page() {
  return (
    <LegalPage title="Effacer mes données" lead="AR War n'a pas de compte et ne garde rien sur un serveur. Tout est sur ton téléphone, et tu peux tout effacer sans nous demander.">
      <h2>Repartir de zéro, en gardant le jeu</h2>
      <ol>
        <li>Ouvre les Paramètres du téléphone, puis Applications.</li>
        <li>Choisis AR War, puis Stockage.</li>
        <li>Touche « Effacer les données ».</li>
      </ol>
      <p>Ton nom, ta progression et tes réglages sont supprimés tout de suite. C&apos;est définitif.</p>
      <h2>Tout supprimer</h2>
      <p>Désinstalle le jeu : ses données partent avec lui.</p>
      <h2>La copie dans ton compte Google</h2>
      <p>Si la sauvegarde Android est active, une copie peut rester dans ton compte Google. Tu peux la supprimer depuis Google Drive, dans la partie Sauvegardes, ou désactiver la sauvegarde dans les paramètres du téléphone.</p>
      <h2>Tes messages</h2>
      <p>Si tu nous as écrit, tu peux demander la suppression de nos échanges : <Email />.</p>
    </LegalPage>
  );
}
