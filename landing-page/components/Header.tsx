import Link from "next/link";
import { SourceLink } from "./SourceLink";
import { StoreAction } from "./StoreAction";

const links = [
  { href: "/#modes", label: "Modes" },
  { href: "/#arsenal", label: "Arsenal" },
  { href: "/#series", label: "Séries" },
  { href: "/#questions", label: "Questions" },
];

export function Header() {
  return (
    <header className="shell absolute inset-x-0 top-0 z-30 flex h-20 items-center justify-between">
      <Link href="/" className="display text-[1.7rem] leading-none" aria-label="AR War, accueil">
        AR War
      </Link>
      <nav aria-label="Principale" className="hidden items-center gap-9 md:flex">
        {links.map((l) => (
          <Link key={l.href} href={l.href} className="py-3 text-soft transition-colors duration-200 hover:text-fg">
            {l.label}
          </Link>
        ))}
      </nav>
      <div className="flex items-center gap-3 md:gap-5">
        <SourceLink compact />
        <StoreAction compact />
      </div>
    </header>
  );
}
