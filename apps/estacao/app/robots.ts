import type { MetadataRoute } from 'next';
import { EH_DEV, SITE_URL } from '@/lib/ambiente';

export const dynamic = 'force-static';

export default function robots(): MetadataRoute.Robots {
  if (EH_DEV) return { rules: { userAgent: '*', disallow: '/' } };
  return {
    rules: { userAgent: '*', allow: '/', disallow: '/api/' },
    sitemap: `${SITE_URL}/sitemap.xml`
  };
}
