import type { MetadataRoute } from "next";
import { legalLinks, site } from "@/lib/site";

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    {
      url: site.url,
      lastModified: new Date(site.siteUpdatedIso),
      changeFrequency: "weekly",
      priority: 1,
    },
    ...legalLinks.map((l) => ({
      url: site.url + l.href,
      lastModified: new Date(site.legalUpdatedIso),
      changeFrequency: "monthly" as const,
      priority: 0.4,
    })),
  ];
}
