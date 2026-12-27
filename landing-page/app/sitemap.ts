import type { MetadataRoute } from "next";
import { legalLinks, site } from "@/lib/site";

export default function sitemap(): MetadataRoute.Sitemap {
  return ["", ...legalLinks.map((l) => l.href)].map((path) => ({ url: site.url + path, priority: path ? 0.4 : 1 }));
}
