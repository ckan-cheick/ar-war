import type { Metadata } from "next";
import { LegalPage } from "@/components/Legal";
import { pageMeta } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Jouer sans danger",
  description: "Les règles de sécurité d'AR War : où jouer, avec qui, et quand s'arrêter.",
  path: "/securite",
});

export default function Page() {
  return (
    <LegalPage title="Jouer sans danger" lead="Tu regardes ton écran et tu te déplaces en même temps. Deux minutes de préparation évitent les accidents." dated={false}>
      <h2>Avant la partie</h2>
      <ul>
        <li>Dégage le sol : câbles, tapis, jouets, meubles bas, animaux.</li>
        <li>Allume la lumière. Le jeu vise mieux et tu vois où tu marches.</li>
        <li>Montre les limites du terrain à tous les joueurs.</li>
      </ul>
      <h2>Où ne jamais jouer</h2>
      <ul>
        <li>Sur une route, un parking, une piste cyclable ou près d&apos;une voie ferrée.</li>
        <li>Près d&apos;un escalier, d&apos;un balcon, d&apos;un toit, d&apos;une piscine ou du vide.</li>
        <li>Dans une école, un transport, un commerce ou tout lieu où ton geste peut être mal compris.</li>
      </ul>
      <h2>Avec qui</h2>
      <p>Vise seulement des personnes qui savent que tu joues et qui sont d&apos;accord. Un inconnu n&apos;est pas une cible, même pour rire.</p>
      <h2>Rien qui ressemble à une vraie arme</h2>
      <p>Tiens ton téléphone à la main. N&apos;y fixe pas de réplique ni d&apos;accessoire en forme d&apos;arme : de loin, un passant ou la police peut croire à une arme réelle.</p>
      <h2>Pendant la partie</h2>
      <ul>
        <li>Marche, ne cours pas. Ne recule jamais sans regarder.</li>
        <li>Garde au moins deux mètres entre les joueurs.</li>
        <li>Fais une pause toutes les vingt minutes, et tout de suite en cas de vertige, de nausée ou de fatigue des yeux.</li>
      </ul>
      <h2>Lumière et épilepsie</h2>
      <p>Le jeu affiche des flammes, des explosions, des éclairs et des parasites. Si toi ou quelqu&apos;un de ta famille avez déjà eu des crises liées à la lumière, demande l&apos;avis d&apos;un médecin avant de jouer.</p>
      <h2>Enfants</h2>
      <p>Un adulte doit rester présent et choisir le lieu de jeu.</p>
    </LegalPage>
  );
}
