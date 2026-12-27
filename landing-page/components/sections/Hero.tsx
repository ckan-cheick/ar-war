import Image from "next/image";
import { StoreAction } from "../StoreAction";
import { FireButton } from "./FireButton";

export function Hero() {
  return (
    <section id="accueil" className="relative flex min-h-svh flex-col overflow-x-clip pb-8 pt-24 md:pb-12">
      <h1 className="display behind shell text-giant" aria-label="Vise pour de vrai">
        <span data-drift="-14" className="block" aria-hidden="true">
          <span data-split="now" className="block">Vise</span>
        </span>
        <span data-drift="10" className="block whitespace-nowrap" aria-hidden="true">
          <span data-split="now" className="block">pour de vrai</span>
        </span>
      </h1>
      <Image src="/armes/rifle.webp" alt="" width={495} height={190} className="static-shot mx-auto my-10 w-[70vw] max-w-3xl" priority />
      <div className="front shell mt-auto flex items-end justify-between gap-8 pt-[34svh] md:pt-10">
        <div className="max-w-[27rem]">
          <p data-rise="now" data-delay="0.55" className="text-lead">
            AR War fait de ton téléphone une arme et de ton salon un champ de bataille. Tu bouges, tu vises, tu tires.
          </p>
          <div data-rise="now" data-delay="0.7" className="mt-7 flex flex-wrap items-center gap-x-6 gap-y-4">
            <a href="#arsenal" className="button">Voir l&apos;arsenal</a>
            <StoreAction compact />
          </div>
        </div>
        <FireButton />
      </div>
    </section>
  );
}
