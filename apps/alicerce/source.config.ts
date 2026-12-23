import { defineConfig, defineDocs } from 'fumadocs-mdx/config';
import { remarkMermaid } from './lib/remark-mermaid.mjs';

/** Documentação técnica gerada do repositório. */
export const docs = defineDocs({
  dir: 'content/docs'
});

/** Páginas de produto (conteúdo escrito à mão, com dados vivos por marcadores). */
export const produto = defineDocs({
  dir: 'content/produto'
});

export default defineConfig({
  mdxOptions: {
    remarkPlugins: [remarkMermaid],
    rehypePlugins: []
  }
});
