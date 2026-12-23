import { defineConfig, defineDocs } from 'fumadocs-mdx/config';
import remarkMermaid from './lib/remark-mermaid.mjs';

/** Documentação técnica (specs, ADRs, estudos), gerada do repositório. Rota /docs. */
export const docs = defineDocs({
  dir: 'content/docs'
});

/** Páginas de produto (conteudo-manual/produto, com marcadores preenchidos pelo sync). */
export const produto = defineDocs({
  dir: 'content/produto'
});

export default defineConfig({
  mdxOptions: {
    remarkPlugins: [remarkMermaid],
    rehypePlugins: []
  }
});
