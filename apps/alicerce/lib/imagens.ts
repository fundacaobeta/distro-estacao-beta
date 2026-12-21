import lista from './imagens.json';

const presentes = new Set<string>(lista);

/** Há o arquivo public/img/<arquivo> neste build? A lista vem de scripts/sync-content.mjs. */
export const temImagem = (arquivo: string) => presentes.has(arquivo);
