import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import { Analytics } from "@vercel/analytics/next";
import { defaultOgImage, site } from "@/lib/site";
import "./globals.css";

const robotoCondensed = localFont({
  variable: "--font-roboto-condensed",
  src: [
    { path: "./fonts/RobotoCondensed-Regular.ttf", weight: "400", style: "normal" },
    { path: "./fonts/RobotoCondensed-Bold.ttf", weight: "700", style: "normal" },
    { path: "./fonts/RobotoCondensed-BoldItalic.ttf", weight: "700", style: "italic" },
  ],
});

const title = "AR War — Jeu de tir en réalité augmentée sur Android";
const description = "Jeu de tir FPS en réalité augmentée sur Android, gratuit et open source. Affronte des drones ou tes amis en duel Wi-Fi local, sans compte ni publicité.";

export const metadata: Metadata = {
  metadataBase: new URL(site.url),
  title: { default: title, template: "%s | AR War" },
  description,
  applicationName: site.name,
  keywords: [
    "AR War",
    "jeu de tir réalité augmentée",
    "FPS réalité augmentée Android",
    "jeu AR Android gratuit",
    "duel multijoueur Wi-Fi local",
    "jeu open source Flutter",
    "augmented reality shooter Android",
  ],
  authors: [{ name: site.publisher, url: site.publisherUrl }],
  creator: site.publisher,
  publisher: site.publisher,
  category: "games",
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    locale: "fr_FR",
    siteName: site.name,
    url: site.url,
    title,
    description,
    images: [defaultOgImage],
  },
  twitter: {
    card: "summary_large_image",
    title,
    description,
    images: [defaultOgImage.url],
  },
  verification: process.env.NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION
    ? { google: process.env.NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION }
    : undefined,
};

export const viewport: Viewport = { themeColor: "#e9edef", colorScheme: "light" };

/**
 * Avant le premier affichage : signale que les textes hors écran seront animés. Si le script d'animation n'arrive pas
 * dans les 4 secondes, tout redevient visible.
 */
const motionFlag = `(function(){var r=document.documentElement;if(matchMedia("(prefers-reduced-motion: reduce)").matches)return;r.classList.add("motion");setTimeout(function(){if(!r.dataset.animated)r.classList.remove("motion")},4000)})()`;

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="fr" className={robotoCondensed.variable} suppressHydrationWarning>
      <body>
        <script dangerouslySetInnerHTML={{ __html: motionFlag }} />
        <a href="#contenu" className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-50 focus:bg-fg focus:px-4 focus:py-3 focus:text-bg">
          Aller au contenu
        </a>
        {children}
        <Analytics />
      </body>
    </html>
  );
}
