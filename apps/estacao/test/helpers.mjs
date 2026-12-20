import { mkdtempSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gerar } from '../scripts/sync-content.mjs';

export const APP = resolve(dirname(fileURLToPath(import.meta.url)), '..');
export const RAIZ = resolve(APP, '..', '..');

/** Roda o sync numa pasta temporária (não mexe em content/docs, que o next pode estar lendo). */
let cache;
export function gerarTemporario() {
  if (cache) return cache;
  const base = mkdtempSync(join(tmpdir(), 'beta-site-estacao-'));
  const saida = join(base, 'docs');
  const dados = join(base, 'dados.json');
  const r = gerar({ raiz: RAIZ, saida, dados });
  cache = { base, saida, dados, produto: join(base, 'produto'), versaoJson: join(base, 'versao.json'), ...r };
  return cache;
}

export function listar(dir, filtro = () => true) {
  const out = [];
  for (const n of readdirSync(dir)) {
    const p = join(dir, n);
    if (n === 'node_modules' || n === '.next' || n === '.open-next' || n === '.source' || n === '.wrangler') continue;
    if (statSync(p).isDirectory()) out.push(...listar(p, filtro));
    else if (filtro(p)) out.push(p);
  }
  return out;
}

export function ler(p) {
  return readFileSync(p, 'utf8');
}

/** URL pública de cada página gerada: content/docs/a/b.md -> /tecnico/a/b; a/index.md -> /tecnico/a */
export function urlsDePaginas(saida) {
  const urls = new Set();
  for (const p of listar(saida, (f) => /\.mdx?$/.test(f))) {
    const rel = relative(saida, p).replace(/\.mdx?$/, '').split('\\').join('/');
    const u = rel === 'index' ? '/tecnico' : rel.endsWith('/index') ? `/tecnico/${rel.slice(0, -6)}` : `/tecnico/${rel}`;
    urls.add(u);
  }
  return urls;
}

export const ROTAS_DO_APP = new Set(['/', '/privacidade']);

/** URLs das páginas de produto geradas (content/produto/x.mdx -> /x). */
export function urlsDeProduto(produto) {
  return new Set(listar(produto, (f) => /\.mdx?$/.test(f)).map((p) => `/${relative(produto, p).replace(/\.mdx?$/, '').split('\\').join('/')}`));
}

/** Todas as rotas válidas: técnicas, de produto e as fixas do app. */
export function rotasValidas(saida, produto) {
  return new Set([...urlsDePaginas(saida), ...urlsDeProduto(produto), ...ROTAS_DO_APP]);
}
