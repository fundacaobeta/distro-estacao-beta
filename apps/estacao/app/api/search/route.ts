import { createSearchAPI } from 'fumadocs-core/search/server';
import { source } from '@/lib/source';
import { fonteProduto } from '@/lib/produto';

export const revalidate = false;

/** Busca nas páginas de produto e na documentação técnica (cada resultado leva ao seu endereço). */
export const { staticGET: GET } = createSearchAPI('advanced', {
  language: 'portuguese',
  indexes: [
    ...fonteProduto.getPages().map((p) => ({ id: `/${p.slugs[0]}`, title: p.data.title, description: p.data.description, url: `/${p.slugs[0]}`, structuredData: p.data.structuredData })),
    ...source.getPages().map((p) => ({ id: p.url, title: p.data.title, description: p.data.description, url: p.url, structuredData: p.data.structuredData }))
  ]
});
