// Ambiente do site. Definido em build por NEXT_PUBLIC_AMBIENTE ("dev" por padrão) e NEXT_PUBLIC_SITE_URL.
// O endereço padrão é um marcador: o domínio real depende do dono (tarefa [humano] da spec).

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
export const SITE_URL = URL_BASE ?? 'https://estacao.exemplo.invalid';
export const AMBIENTE = process.env.NEXT_PUBLIC_AMBIENTE ?? 'dev';
export const EH_DEV = AMBIENTE === 'dev';
export const GITHUB = 'https://github.com/fundacaobeta/distro-estacao-beta';
