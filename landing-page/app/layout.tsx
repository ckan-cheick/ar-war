import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import { site } from "@/lib/site";
import "./globals.css";

const robotoCondensed = localFont({
  variable: "--font-roboto-condensed",
  src: [
    { path: "./fonts/RobotoCondensed-Regular.ttf", weight: "400", style: "normal" },
    { path: "./fonts/RobotoCondensed-Bold.ttf", weight: "700", style: "normal" },
    { path: "./fonts/RobotoCondensed-BoldItalic.ttf", weight: "700", style: "italic" },
  ],
});

const title = "AR War, le jeu de tir qui se joue dans ta pièce";
const description = "Ton téléphone devient une arme et ton salon un champ de bataille. Bouge pour viser, affronte des drones ou tes amis. Android, sans compte ni publicité.";

export const metadata: Metadata = {
  metadataBase: new URL(site.url),
  title: { default: title, template: "%s | AR War" },
  description,
  applicationName: "AR War",
  alternates: { canonical: "./" },
  openGraph: { type: "website", locale: "fr_FR", siteName: "AR War", title, description, images: [{ url: "/partage.jpg", width: 1200, height: 630, alt: "Le fusil KR-7 Harmattan face à un drone" }] },
  twitter: { card: "summary_large_image", title, description, images: ["/partage.jpg"] },
};

export const viewport: Viewport = { themeColor: "#e9edef", colorScheme: "light" };

/**
 * Avant le premier affichage : signale que les textes seront animés. Si le script d'animation n'arrive pas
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
      </body>
    </html>
  );
}
