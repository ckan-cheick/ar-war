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
import { questions } from "@/lib/game";
import { site } from "@/lib/site";

const structured = [
  { "@context": "https://schema.org", "@type": "MobileApplication", name: site.name, operatingSystem: "Android 7.0+", applicationCategory: "GameApplication", softwareVersion: site.version, inLanguage: "fr" },
  { "@context": "https://schema.org", "@type": "FAQPage", mainEntity: questions.map((x) => ({ "@type": "Question", name: x.q, acceptedAnswer: { "@type": "Answer", text: x.a } })) },
];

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
