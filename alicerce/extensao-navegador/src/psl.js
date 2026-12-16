// Extracao do dominio registravel (eTLD+1) com a Public Suffix List embutida (MPL-2.0).
// Algoritmo: https://github.com/publicsuffix/list/wiki/Format#algorithm
import { PSL_REGRAS, PSL_VERSAO } from './psl-data.js';

export { PSL_VERSAO };

const normais = new Set();
const curingas = new Set(); // "*.ck" guarda "ck"
const excecoes = new Set();
for (const r of PSL_REGRAS) {
  if (r.startsWith('!')) excecoes.add(r.slice(1));
  else if (r.startsWith('*.')) curingas.add(r.slice(2));
  else normais.add(r);
}

const IPV4 = /^\d{1,3}(\.\d{1,3}){3}$/;

/** Devolve o eTLD+1 de um nome de host, ou null (IP, host de um rotulo, o proprio sufixo, entrada invalida). */
export function etld1(host) {
  if (typeof host !== 'string') return null;
  let h = host.trim().toLowerCase();
  if (h.endsWith('.')) h = h.slice(0, -1);
  if (!h || h.includes(':') || h.startsWith('[') || IPV4.test(h)) return null;
  const rotulos = h.split('.');
  if (rotulos.some((r) => r === '' || !/^[a-z0-9_-]+$/.test(r))) return null;
  const n = rotulos.length;
  const cauda = (i) => rotulos.slice(i).join('.');

  let tamSufixo = 1; // regra implicita "*"
  let achou = false;
  for (let i = 0; i < n && !achou; i++) {
    if (excecoes.has(cauda(i))) { tamSufixo = n - i - 1; achou = true; }
  }
  for (let i = 0; i < n && !achou; i++) {
    if (normais.has(cauda(i)) || (i + 1 < n && curingas.has(cauda(i + 1)))) {
      tamSufixo = n - i; achou = true;
    }
  }
  if (n <= tamSufixo) return null;
  return rotulos.slice(n - tamSufixo - 1).join('.');
}

/** eTLD+1 de uma URL http(s). Nunca devolve nada alem do dominio. */
export function dominioDaUrl(url) {
  let u;
  try { u = new URL(url); } catch { return null; }
  if (u.protocol !== 'http:' && u.protocol !== 'https:') return null;
  return etld1(u.hostname);
}
