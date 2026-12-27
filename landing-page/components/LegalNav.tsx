"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { legalLinks } from "@/lib/site";

export function LegalNav() {
  const path = usePathname();
  return (
    <nav aria-label="Pages d'information" className="order-last border-t border-rule pt-8 lg:order-none lg:border-0 lg:pt-3">
      <ul className="lg:sticky lg:top-12">
        {legalLinks.map((l) => (
          <li key={l.href}>
            <Link href={l.href} aria-current={path === l.href ? "page" : undefined} className="block py-2 text-soft transition-colors duration-200 hover:text-fg aria-[current=page]:font-bold aria-[current=page]:text-fg">
              {l.label}
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}
