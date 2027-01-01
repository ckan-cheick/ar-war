import { site } from "@/lib/site";
import { StoreAction } from "../StoreAction";
import { Range } from "./Range";

/** Le salon : une image pour les écrans larges, une autre, cadrée en hauteur, pour les téléphones. Déjà compressées, servies telles quelles. */
function Room() {
  return (
    <div className="room" data-room-scroll>
      <picture data-room className="block h-full w-full">
        <source media="(max-aspect-ratio: 9/10)" srcSet="/salon-haut.webp" width={900} height={1710} />
        {/* 35 Ko et deux cadrages selon l'écran : l'optimiseur de Next n'apporterait rien. */}
        <img src="/salon-large.webp" width={1920} height={1080} alt="Salon vu à travers la caméra d'AR War" fetchPriority="high" className="h-full w-full object-cover object-[50%_72%]" />
      </picture>
    </div>
  );
}

export function Hero() {
  return (
    <Range>
      <Room />
      <div className="front shell pointer-events-none pt-[clamp(5.2rem,14svh,9rem)]">
        <p className="mb-3 text-small font-bold uppercase tracking-[0.14em] text-soft">
          AR War · Jeu de tir en réalité augmentée · Android
        </p>
        <h1 className="display text-hero">
          <span data-split="now" className="block">Vise</span>
          <span data-split="now" className="block whitespace-nowrap">pour de vrai</span>
        </h1>
        <p data-rise="now" data-delay="0.5" className="mt-[clamp(0.9rem,2.6svh,1.75rem)] max-w-[27rem] text-lead">
          Ton téléphone devient une arme, ton salon un champ de bataille. Affronte des drones ou tes amis en duel Wi-Fi local.
        </p>
        <div data-rise="now" data-delay="0.65" className="mt-[clamp(1.1rem,3.4svh,2.25rem)] flex flex-wrap items-center gap-x-6 gap-y-3">
          <a href="#arsenal" className="button pointer-events-auto">Voir l&apos;arsenal</a>
          {site.playStoreUrl ? (
            <span className="pointer-events-auto"><StoreAction compact /></span>
          ) : (
            <a href={site.releaseUrl} className="link pointer-events-auto py-2 font-bold">
              Télécharger l&apos;APK (v{site.version})
            </a>
          )}
        </div>
      </div>
    </Range>
  );
}
