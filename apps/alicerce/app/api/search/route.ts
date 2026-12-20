import { createSearchAPI } from 'fumadocs-core/search/server';
import { paginasProduto, source } from '@/lib/source';

// A busca roda no próprio servidor do site, sobre o conteúdo gerado (produto e documentação técnica). Nada sai para terceiros.
const paginas = [...paginasProduto.getPages(), ...source.getPages()];

export const { GET } = createSearchAPI('advanced', {
  indexes: paginas.map((p) => ({
    id: p.url,
    title: p.data.title,
    description: p.data.description,
    url: p.url,
    structuredData: p.data.structuredData
  }))
});
