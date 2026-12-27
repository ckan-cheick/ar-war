import type { Metadata } from "next";
import Link from "next/link";
import { Header } from "@/components/Header";

export const metadata: Metadata = { title: "Page introuvable" };

export default function NotFound() {
  return (
    <>
      <Header />
      <main id="contenu" className="shell flex min-h-svh flex-col items-start justify-center">
        <h1 className="display text-huge">Tir manqué</h1>
        <p className="mt-6 max-w-[40ch] text-lead text-soft">Cette page n&apos;existe pas ou a changé d&apos;adresse.</p>
        <Link href="/" className="button mt-9">Revenir à l&apos;accueil</Link>
      </main>
    </>
  );
}
