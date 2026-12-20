import type { MetadataRoute } from 'next';
import { source } from '@/lib/source';
import { SITE_URL } from '@/lib/ambiente';

export const dynamic = 'force-static';

export default function sitemap(): MetadataRoute.Sitemap {
  return [
    { url: `${SITE_URL}/`, changeFrequency: 'monthly', priority: 1 },
    { url: `${SITE_URL}/privacidade`, changeFrequency: 'yearly', priority: 0.3 },
    ...source.getPages().map((p) => ({ url: `${SITE_URL}${p.url}`, changeFrequency: 'monthly' as const, priority: p.url === '/docs' ? 0.9 : 0.6 }))
  ];
}
