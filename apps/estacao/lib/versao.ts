import versaoJson from './versao.json';

// Gerado por scripts/sync-content.mjs a partir de ../../VERSION (ou da constante do sync).
export const VERSAO = versaoJson.versao as string;
export const TEM_NOVIDADES = Boolean(versaoJson.novidades);
