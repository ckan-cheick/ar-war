import type { ReactNode } from "react";
import { Footer } from "@/components/Footer";
import { Header } from "@/components/Header";
import { LegalNav } from "@/components/LegalNav";

export default function LegalLayout({ children }: { children: ReactNode }) {
  return (
    <>
      <Header />
      <main id="contenu" className="shell grid gap-12 pb-16 pt-32 lg:grid-cols-[15rem_1fr] lg:gap-20 lg:pt-44">
        <LegalNav />
        {children}
      </main>
      <Footer />
    </>
  );
}
