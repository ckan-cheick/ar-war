import Image from "next/image";
import { site } from "@/lib/site";
import { StoreAction } from "../StoreAction";

export function Final() {
  return (
    <section id="fin" className="relative flex min-h-svh flex-col items-center justify-between overflow-x-clip py-20 text-center">
      <h2 className="display behind shell text-huge"><span data-split className="block">Ton salon t&apos;attend</span></h2>
      <Image src="/armes/rifle.webp" alt="Fusil d'assaut KR-7 Harmattan d'AR War" width={495} height={190} className="static-shot my-10 w-[60vw] max-w-2xl" />
      <div className="front shell">
        <StoreAction />
        <p className="mt-3 text-soft">
          Android 7 ou plus récent{!site.playStoreUrl && " · Bientôt sur Google Play"}
        </p>
      </div>
    </section>
  );
}
