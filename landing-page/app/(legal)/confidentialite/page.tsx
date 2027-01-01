import type { Metadata } from "next";
import Link from "next/link";
import { Email, LegalPage, Value } from "@/components/Legal";
import { pageMeta, site } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Politique de confidentialité",
  description: "Ce qu'AR War fait de la caméra et des données : images analysées sur le téléphone, aucun compte, aucune publicité.",
  path: "/confidentialite",
});

export default function Page() {
  return (
    <LegalPage title="Confidentialité" lead="AR War utilise ta caméra pour jouer. Les images restent sur ton téléphone : elles ne sont jamais enregistrées ni envoyées. Le jeu n'a ni compte, ni publicité, ni serveur.">
      <h2>Qui est responsable</h2>
      <p>Cette politique concerne l&apos;application Android {site.name} ({site.packageId}) et ce site. Le responsable est <Value of={site.publisher} label="nom de l'éditeur" />, <Value of={site.country} label="pays" />. Contact : <Email />.</p>

      <h2>La caméra</h2>
      <p>Le jeu demande l&apos;accès à la caméra pour afficher ta pièce, suivre tes mouvements et repérer la silhouette des joueurs que tu vises. Cette analyse se fait sur ton téléphone, image par image, pendant la partie. Aucune photo ni vidéo n&apos;est enregistrée. Aucune image n&apos;est envoyée, ni à nous, ni aux autres joueurs, ni à Google.</p>
      <p>Le jeu ne reconnaît pas les visages et n&apos;identifie personne. Il n&apos;utilise pas le micro et n&apos;accède ni à tes photos, ni à ta position.</p>

      <h2>Ce qui est gardé sur ton téléphone</h2>
      <ul>
        <li>ton nom de joueur (« Soldat » si tu ne le changes pas) et ton arme préférée ;</li>
        <li>ta progression : expérience, éliminations, parties, victoires, tirs à la tête, meilleurs scores ;</li>
        <li>tes réglages : volume, vibrations, aide à la visée, qualité de la caméra.</li>
      </ul>
      <p>Nous n&apos;avons pas accès à ces informations. Si la sauvegarde Android est active sur ton téléphone, Google peut en garder une copie dans ton propre compte Google.</p>

      <h2>Le Duel réel</h2>
      <p>En duel, les téléphones se parlent directement sur le même Wi-Fi, sans passer par internet. Pendant la partie, les autres joueurs reçoivent ton nom de joueur, ton équipe, ta santé, tes touches et tes éliminations. À partir de trois joueurs, ils reçoivent aussi une empreinte des couleurs de tes vêtements : seize nombres, sans image, qui servent à savoir qui a été touché. Ces échanges ne sont pas gardés après la partie.</p>
      <p>Ces messages ne sont pas chiffrés. Joue sur un Wi-Fi que tu connais, et choisis un pseudo plutôt que ton vrai nom.</p>

      <h2>Google ML Kit</h2>
      <p>Pour repérer les silhouettes, le jeu utilise ML Kit, un outil de Google qui fonctionne sur le téléphone. Les images ne sont pas envoyées à Google. En revanche, ML Kit peut lui transmettre, par une connexion chiffrée, des informations techniques sur son fonctionnement :</p>
      <ul>
        <li>le modèle du téléphone et la version d&apos;Android ;</li>
        <li>le nom et la version de l&apos;application ;</li>
        <li>un identifiant propre à l&apos;installation, qui ne sert pas à te reconnaître ailleurs ;</li>
        <li>des mesures de performance, la taille des données traitées et des codes d&apos;erreur.</li>
      </ul>
      <p>Le détail est publié par Google : <a href="https://developers.google.com/ml-kit/android-data-disclosure" rel="noreferrer">données utilisées par ML Kit</a> et <a href="https://policies.google.com/privacy" rel="noreferrer">règles de confidentialité de Google</a>.</p>

      <h2>Les autorisations demandées</h2>
      <table>
        <thead><tr><th scope="col">Autorisation</th><th scope="col">Pourquoi</th></tr></thead>
        <tbody>
          <tr><td>Caméra</td><td>Afficher la pièce, suivre les mouvements, viser</td></tr>
          <tr><td>Réseau et Wi-Fi</td><td>Trouver et relier les téléphones en duel ; données techniques de ML Kit</td></tr>
          <tr><td>Vibreur</td><td>Faire sentir les tirs et les touches</td></tr>
        </tbody>
      </table>

      <h2>Pas de vente, pas de publicité</h2>
      <p>Nous ne vendons ni ne louons aucune donnée. L&apos;application ne contient ni publicité, ni outil de statistiques ajouté par nous.</p>

      <h2>Les enfants</h2>
      <p>Nous ne recueillons sciemment aucune information sur des enfants. Si tu es parent et que tu as une question, écris-nous.</p>

      <h2>Tes droits</h2>
      <p>Tu peux tout effacer toi-même : la marche à suivre est sur la page <Link href="/donnees">Effacer mes données</Link>. Selon ton pays, tu peux aussi demander l&apos;accès, la correction ou l&apos;effacement de tes données, et t&apos;adresser à l&apos;autorité de protection des données. Comme nous ne recevons rien de l&apos;application, nous ne détenons que les messages que tu nous envoies.</p>

      <h2>Ce site</h2>
      <p>Ce site ne dépose aucun cookie et n&apos;affiche aucune publicité. Il utilise <a href="https://vercel.com/docs/analytics/privacy-policy" rel="noreferrer">Vercel Web Analytics</a> pour compter les visites de façon agrégée et anonyme, sans cookie ni suivi entre sites (pages vues, pays approximatif, type d&apos;appareil et provenance). Comme tout site, son hébergeur (<Value of={site.host} label="hébergeur" />) peut garder un journal technique des visites, avec l&apos;adresse IP, pour des raisons de sécurité.</p>

      <h2>Changements</h2>
      <p>Si le jeu change sa façon d&apos;utiliser les données, cette page sera mise à jour avant, avec une nouvelle date.</p>
    </LegalPage>
  );
}
