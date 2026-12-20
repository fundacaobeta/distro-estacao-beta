import { loader } from 'fumadocs-core/source';
import { produto } from '../.source/server';

/** Páginas de produto. A URL pública é /<slug>; o baseUrl abaixo só serve para o loader. */
export const fonteProduto = loader({
  baseUrl: '/_produto',
  source: produto.toFumadocsSource()
});
