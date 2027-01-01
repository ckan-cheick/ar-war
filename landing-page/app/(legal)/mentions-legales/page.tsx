import type { Metadata } from "next";
import { Email, LegalPage, Value } from "@/components/Legal";
import { pageMeta, site } from "@/lib/site";

export const metadata: Metadata = pageMeta({
  title: "Mentions légales",
  description: "Éditeur, hébergeur et crédits du site AR War.",
  path: "/mentions-legales",
});

export default function Page() {
  return (
    <LegalPage title="Mentions légales" lead="Qui publie ce site et ce jeu, et comment nous joindre.">
      <dl>
        <dt>Éditeur et responsable de la publication</dt>
        <dd><Value of={site.publisher} label="nom de l'éditeur" />, <Value of={site.country} label="pays" /></dd>
        <dt>Contact</dt>
        <dd><Email /></dd>
        <dt>Hébergeur du site</dt>
        <dd><Value of={site.host} label="nom et adresse de l'hébergeur" /></dd>
      </dl>
      <h2>Propriété</h2>
      <p>Le code, les modèles 3D, les sons et les textes de {site.name} sont publiés sous licence MIT, avec leur <a href={site.sourceUrl} rel="noreferrer">code source</a>. Les éléments d&apos;autres auteurs gardent leur propre licence. Les noms d&apos;armes sont inventés et ne désignent aucun fabricant réel.</p>
      <h2>Police de caractères</h2>
      <p>Roboto Condensed, de Christian Robertson, sous licence libre.</p>
      <h2>Marques</h2>
      <p>Android et Google Play sont des marques de Google LLC. {site.name} n&apos;est ni affilié à Google, ni soutenu par Google.</p>
    </LegalPage>
  );
}
