// Dados fixos do site. O que muda por ambiente vem de variáveis públicas lidas no build.
export const NOME = 'BETA Alicerce';

/** Endereço público do site, só se a variável for uma URL http(s) real (nunca .invalid nem localhost). Sem ela, não há og:url, og:image nem canonical. */
function urlBaseValida(v: string | undefined): string | undefined {
  if (!v) return undefined;
  try {
    const u = new URL(v.trim());
    if (u.protocol !== 'https:' && u.protocol !== 'http:') return undefined;
    if (u.hostname.endsWith('.invalid') || u.hostname === 'localhost') return undefined;
    return u.origin;
  } catch {
    return undefined;
  }
}
export const URL_BASE = urlBaseValida(process.env.NEXT_PUBLIC_SITE_URL);
/** Só para sitemap e robots; o marcador `.invalid` nunca vai para title, description nem og:*. */
export const SITE_URL = URL_BASE ?? 'https://alicerce.exemplo.invalid';
export const AMBIENTE = process.env.NEXT_PUBLIC_AMBIENTE ?? 'dev';
export const EH_DEV = AMBIENTE !== 'producao';
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';

export const DESCRICAO =
  'O BETA Alicerce reúne identidade, gestão, servidores e segurança ao redor da Estação Beta, a distro Linux da Fundação Beta para o setor público. Código aberto, custo zero de licença.';
