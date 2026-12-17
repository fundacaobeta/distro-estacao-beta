// Deteccao de login por redirecionamento OAuth/OIDC/SAML. Olha so o host, o caminho e os NOMES
// dos parametros da URL. Do parametro redirect_uri guarda apenas o eTLD+1 (nunca o valor).
import { etld1, dominioDaUrl } from './psl.js';

/**
 * @returns {{metodo:'oauth'|'sso'|'desconhecido', destino:string|null}|null}
 * destino: eTLD+1 do servico que iniciou o login, quando a URL informa (redirect_uri).
 */
export function classificarLogin(url) {
  let u;
  try { u = new URL(url); } catch { return null; }
  if (u.protocol !== 'http:' && u.protocol !== 'https:') return null;
  const host = u.hostname.toLowerCase();
  const caminho = u.pathname.toLowerCase();
  const p = u.searchParams;

  let metodo = null;
  if (host === 'accounts.google.com' && (caminho.startsWith('/o/oauth2') || caminho.startsWith('/signin/oauth'))) metodo = 'oauth';
  else if ((host === 'login.microsoftonline.com' || host === 'login.live.com') && /\/saml2(\/|$)/.test(caminho)) metodo = 'sso';
  else if ((host === 'login.microsoftonline.com' || host === 'login.live.com') && /\/oauth2(\/|$)/.test(caminho)) metodo = 'oauth';
  else if (caminho.includes('/protocol/openid-connect/')) metodo = 'sso'; // Keycloak (OIDC)
  else if (caminho.includes('/protocol/saml') || p.has('SAMLRequest')) metodo = 'sso';
  else if (/^\/(saml2?|adfs\/ls)(\/|$)/.test(caminho) || /\/sso\/saml(\/|$)/.test(caminho)) metodo = 'sso';
  else if (host === 'github.com' && caminho === '/login/oauth/authorize') metodo = 'oauth';
  else if (host === 'appleid.apple.com' && caminho === '/auth/authorize') metodo = 'oauth';
  else if (p.has('response_type') && p.has('client_id')) metodo = 'oauth'; // pedido de autorizacao generico
  // Endpoint de autorizacao nao reconhecido: ha sinal de autenticacao, mas nao ha metodo classificavel.
  else if (/\/(oauth2?\/)?authori[sz]e\/?$/.test(caminho) || p.has('response_type')) metodo = 'desconhecido';
  if (!metodo) return null;

  let destino = null;
  const ru = p.get('redirect_uri');
  if (ru) destino = dominioDaUrl(ru);
  return { metodo, destino };
}

export { etld1 };
