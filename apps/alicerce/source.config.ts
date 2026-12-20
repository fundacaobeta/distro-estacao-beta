import { defineConfig, defineDocs } from 'fumadocs-mdx/config';

/** Documentação técnica gerada do repositório. */
export const docs = defineDocs({
  dir: 'content/tecnico'
});

/** Páginas de produto (conteúdo escrito à mão, com dados vivos por marcadores). */
export const produto = defineDocs({
  dir: 'content/produto'
});

export default defineConfig({
  mdxOptions: {
    remarkPlugins: [],
    rehypePlugins: []
  }
});
