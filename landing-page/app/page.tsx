import { Director } from "@/components/Director";
import { Footer } from "@/components/Footer";
import { Header } from "@/components/Header";
import { Arsenal } from "@/components/sections/Arsenal";
import { Final } from "@/components/sections/Final";
import { Hero } from "@/components/sections/Hero";
import { Manifest } from "@/components/sections/Manifest";
import { Modes } from "@/components/sections/Modes";
import { Series } from "@/components/sections/Series";
import { Trust } from "@/components/sections/Trust";
import { Vision } from "@/components/sections/Vision";
import { StageLoader } from "@/components/StageLoader";
import { modes, questions } from "@/lib/game";
import { site } from "@/lib/site";

const structured = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "WebSite",
      "@id": `${site.url}/#website`,
      name: site.name,
      url: site.url,
      inLanguage: "fr-FR",
      publisher: { "@id": `${site.url}/#author` },
    },
    {
      "@type": "Person",
      "@id": `${site.url}/#author`,
      name: site.publisher,
      url: site.publisherUrl,
      sameAs: [site.publisherUrl, site.sourceUrl],
    },
    {
      "@type": ["MobileApplication", "VideoGame"],
      "@id": `${site.url}/#app`,
      name: site.name,
      description:
        "Jeu de tir FPS en réalité augmentée sur Android, gratuit et open source. Affronte des drones virtuels en solo ou tes amis en duel Wi-Fi local (2 à 8 joueurs), sans compte ni publicité.",
      url: site.url,
      image: `${site.url}/partage.jpg`,
      screenshot: modes.map((m) => `${site.url}/ecrans/${m.key}.webp`),
      operatingSystem: "Android 7.0+",
      gamePlatform: "Android",
      applicationCategory: "GameApplication",
      genre: ["First-person shooter", "Augmented reality"],
      playMode: ["SinglePlayer", "MultiPlayer"],
      numberOfPlayers: { "@type": "QuantitativeValue", minValue: 1, maxValue: 8 },
      softwareVersion: site.version,
      inLanguage: "fr",
      isAccessibleForFree: true,
      license: "https://opensource.org/licenses/MIT",
      downloadUrl: site.playStoreUrl || site.releaseUrl,
      featureList: [
        "Mode Survie solo contre des vagues de drones en réalité augmentée",
        "Mode Cible libre avec détection de silhouette sur l'appareil",
        "Mode Duel réel de 2 à 8 joueurs en Wi-Fi local sans serveur",
        "Cinq armes, trois grenades, séries d'éliminations et visions nocturne et thermique",
        "Suivi visuel sans gyroscope, aucun compte et aucune publicité",
      ],
      offers: {
        "@type": "Offer",
        price: "0",
        priceCurrency: "EUR",
        availability: "https://schema.org/InStock",
      },
      author: { "@id": `${site.url}/#author` },
      publisher: { "@id": `${site.url}/#author` },
      sameAs: [site.sourceUrl],
    },
    {
      "@type": "FAQPage",
      "@id": `${site.url}/#faq`,
      mainEntity: questions.map((x) => ({
        "@type": "Question",
        name: x.q,
        acceptedAnswer: { "@type": "Answer", text: x.a },
      })),
    },
  ],
};

export default function Page() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(structured).replace(/</g, "\\u003c") }} />
      <StageLoader />
      <Header />
      <main id="contenu">
        <Hero />
        <Manifest />
        <Modes />
        <Arsenal />
        <Series />
        <Vision />
        <Trust />
        <Final />
      </main>
      <Footer stage />
      <Director />
    </>
  );
}
