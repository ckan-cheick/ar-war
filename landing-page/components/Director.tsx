"use client";

import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { SplitText } from "gsap/SplitText";
import Lenis from "lenis";
import { page, scroll, type ScrollKey } from "./stage/state";

gsap.registerPlugin(useGSAP, ScrollTrigger, SplitText);

/** Met en scène la page : défilement doux, avancement des sections pour la 3D, entrées des textes, passage à la nuit. */
export function Director() {
  useGSAP(() => {
    const root = document.documentElement;
    const mm = gsap.matchMedia();

    mm.add("(prefers-reduced-motion: no-preference)", () => {
      const lenis = new Lenis({ anchors: { offset: 0 }, lerp: 0.12 });
      lenis.on("scroll", ScrollTrigger.update);
      const tick = (t: number) => lenis.raf(t * 1000);
      gsap.ticker.add(tick);
      gsap.ticker.lagSmoothing(0);

      // Avancement lu par la scène 3D.
      const track = (key: ScrollKey, trigger: string, start: string, end: string) =>
        ScrollTrigger.create({ trigger, start, end, onUpdate: (s) => void (scroll[key] = s.progress), onRefresh: (s) => void (scroll[key] = s.progress) });
      track("hero", "#accueil", "top top", "bottom top");
      for (const [key, id] of [["manifest", "#arme"], ["modes", "#modes"], ["arsenal", "#arsenal"], ["series", "#series"]] as const) {
        track(key, id, "top top", "bottom bottom");
        track(`${key}In`, id, "top bottom", "top top");
      }
      track("visionIn", "#vision", "top bottom", "top top");
      track("finalIn", "#fin", "top bottom", "bottom bottom");
      ScrollTrigger.create({
        trigger: "#pied",
        start: "top bottom",
        end: "bottom bottom",
        onUpdate: (s) => void (scroll.footer = s.progress),
        onRefresh: (s) => {
          scroll.footer = s.progress;
          page.footer = (document.querySelector<HTMLElement>("#pied")?.offsetHeight ?? innerHeight) / innerHeight;
        },
      });

      // La page passe à la nuit pour les séries et les visions, puis pour le pied de page.
      const night = (s: ScrollTrigger) => void (root.dataset.tone = s.isActive ? "night" : "day");
      ScrollTrigger.create({ trigger: "#series", start: "top 55%", endTrigger: "#vision", end: "bottom 45%", onToggle: night });
      ScrollTrigger.create({ trigger: "#pied", start: "top 62%", end: "max", onEnter: () => void (root.dataset.tone = "night"), onLeaveBack: () => void (root.dataset.tone = "day") });

      // Titres : chaque ligne sort de son masque, mot après mot.
      const splits: SplitText[] = [];
      gsap.utils.toArray<HTMLElement>("[data-split]").forEach((el) => {
        const now = el.dataset.split === "now";
        splits.push(
          SplitText.create(el, {
            type: "lines,words",
            mask: "lines",
            linesClass: "split-line",
            autoSplit: true,
            onSplit: (self) => {
              gsap.set(el, { visibility: "visible" });
              return gsap.from(self.words, {
                yPercent: 118,
                rotation: 5,
                transformOrigin: "0% 100%",
                duration: 0.95,
                ease: "power4.out",
                stagger: 0.055,
                delay: now ? 0.1 : 0,
                scrollTrigger: now ? undefined : { trigger: el, start: "top 84%", once: true },
              });
            },
          }),
        );
      });
      gsap.utils.toArray<HTMLElement>("[data-rise]").forEach((el) => {
        const now = el.dataset.rise === "now";
        gsap.fromTo(el, { autoAlpha: 0, y: 26 }, { autoAlpha: 1, y: 0, duration: 0.8, ease: "power3.out", delay: now ? Number(el.dataset.delay ?? 0.45) : 0, scrollTrigger: now ? undefined : { trigger: el, start: "top 88%", once: true } });
      });

      // Héros : le salon s'éloigne moins vite que le texte, et bouge un peu avec la souris.
      gsap.fromTo("[data-room]", { scale: 1.12 }, { scale: 1.04, duration: 1.8, ease: "power3.out" });
      gsap.to("[data-room-scroll]", { yPercent: 14, ease: "none", scrollTrigger: { trigger: "#accueil", start: "top top", end: "bottom top", scrub: true } });
      const roomX = gsap.quickTo("[data-room]", "xPercent", { duration: 0.9, ease: "power3.out" });
      const roomY = gsap.quickTo("[data-room]", "yPercent", { duration: 0.9, ease: "power3.out" });
      const look = (e: PointerEvent) => {
        if (e.pointerType !== "mouse") return;
        roomX((0.5 - e.clientX / innerWidth) * 2.4);
        roomY((0.5 - e.clientY / innerHeight) * 1.8);
      };
      addEventListener("pointermove", look, { passive: true });

      // « Ton téléphone est l'arme » s'allume mot par mot.
      const words = gsap.utils.toArray<HTMLElement>("#arme [data-word]");
      gsap.fromTo(words, { opacity: 0.1 }, { opacity: 1, stagger: 0.5, duration: 0.5, ease: "none", scrollTrigger: { trigger: "#arme", start: "top 60%", end: "top+=70% top", scrub: 0.4 } });

      // Visions : deux volets glissent sur l'image.
      const wipe = gsap.timeline({ defaults: { ease: "power1.inOut" }, scrollTrigger: { trigger: "#vision", start: "top top", end: "bottom bottom", scrub: 0.5 } });
      wipe.fromTo("[data-shot='nocturne']", { clipPath: "inset(0% 0% 0% 100%)" }, { clipPath: "inset(0% 0% 0% 0%)", duration: 1 }, 0.35).fromTo("[data-shot='thermique']", { clipPath: "inset(0% 0% 0% 100%)" }, { clipPath: "inset(0% 0% 0% 0%)", duration: 1 }, 1.75).to({}, { duration: 0.35 });
      gsap.fromTo("[data-frame]", { scale: 0.82, yPercent: 12 }, { scale: 1, yPercent: 0, ease: "none", scrollTrigger: { trigger: "#vision", start: "top bottom", end: "top top", scrub: true } });

      root.dataset.animated = "true";
      const refresh = () => ScrollTrigger.refresh();
      void document.fonts.ready.then(refresh);

      return () => {
        removeEventListener("pointermove", look);
        gsap.ticker.remove(tick);
        lenis.destroy();
        splits.forEach((s) => s.revert());
        root.dataset.tone = "day";
        for (const k of Object.keys(scroll) as ScrollKey[]) scroll[k] = 0;
      };
    });
    return () => mm.revert();
  });

  return null;
}
