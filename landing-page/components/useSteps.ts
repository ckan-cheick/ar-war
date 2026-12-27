"use client";

import { useGSAP } from "@gsap/react";
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { useCallback, useRef, useState } from "react";

gsap.registerPlugin(useGSAP, ScrollTrigger);

/** Étape courante d'une section épinglée, et de quoi y aller d'un clic. */
export function useSteps(count: number) {
  const section = useRef<HTMLElement>(null);
  const [step, setStep] = useState(0);
  useGSAP(
    () => {
      ScrollTrigger.create({
        trigger: section.current,
        start: "top top",
        end: "bottom bottom",
        onUpdate: (s) => setStep(Math.min(count - 1, Math.floor(s.progress * count))),
      });
    },
    { scope: section },
  );
  const go = useCallback(
    (i: number) => {
      const el = section.current;
      if (!el) return;
      const top = el.getBoundingClientRect().top + scrollY, room = el.offsetHeight - innerHeight;
      scrollTo({ top: top + room * ((i + 0.5) / count), behavior: "smooth" });
    },
    [count],
  );
  return { section, step, go };
}
