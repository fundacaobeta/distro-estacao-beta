// Testes do código do app: nada de rastreador, fonte externa, rota de pedidos, segredo ou identificador de conta.
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = resolve(fileURLToPath(new URL('..', import.meta.url)));
const IGNORA = new Set(['node_modules', '.next', '.open-next', '.wrangler', '.source', 'content', '.yarn', 'test']);

function varre(dir) {
  const out = [];
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    if (IGNORA.has(e.name)) continue;
    const p = join(dir, e.name);
    if (e.isDirectory()) out.push(...varre(p));
    else if (/\.(tsx?|mjs|css|json|jsonc|svg|md|mdx|sh|yml|yaml)$/.test(e.name) && e.name !== 'yarn.lock' && e.name !== 'alicerce-data.json' && e.name !== 'versao.json') out.push(p);
  }
  return out;
}
const fontes = varre(APP).map((p) => [relative(APP, p), readFileSync(p, 'utf8')]);

describe('código do app', () => {
  it('não tem caminho absoluto de máquina', () => {
    for (const [rel, t] of fontes) assert.doesNotMatch(t, /\/Users\/|\/Volumes\/|\/private\/var\//, rel);
  });

  it('não referencia rastreador, CDN nem fonte externa', () => {
    const proibidos = /google-analytics|googletagmanager|doubleclick|facebook\.net|hotjar|plausible\.io|matomo|mixpanel|clarity\.ms|fonts\.googleapis|fonts\.gstatic|cdn\.jsdelivr|unpkg\.com|cdnjs|next\/font\/google/i;
    for (const [rel, t] of fontes) {
      if (rel === 'test/codigo.test.mjs') continue;
      assert.doesNotMatch(t, proibidos, rel);
    }
  });

  it('não leva nada do modelo que não pertence a este site', () => {
    const proibidos = /funciona-para-mim|\/api\/pedidos|@acordo\/|d1_databases|TURNSTILE|PNCP|analise-local|dev-acordo\.fundacaobeta/i;
    for (const [rel, t] of fontes) assert.doesNotMatch(t, proibidos, rel);
  });

  it('wrangler.jsonc não traz domínio real nem identificador de conta', () => {
    const w = readFileSync(join(APP, 'wrangler.jsonc'), 'utf8');
    assert.doesNotMatch(w, /"account_id"\s*:\s*"[0-9a-f]{32}"/);
    assert.doesNotMatch(w, /fundacaobeta\.com\.br/);
    assert.match(w, /exemplo\.invalid|CLOUDFLARE_ACCOUNT_ID/);
  });

  it('o layout raiz declara pt-BR e o ícone existe', () => {
    assert.match(readFileSync(join(APP, 'app/layout.tsx'), 'utf8'), /lang="pt-BR"/);
    assert.ok(statSync(join(APP, 'app/icon.svg')).size > 0);
  });

  it('nenhum arquivo do app passa de 1 MB', () => {
    for (const p of varre(APP)) assert.ok(statSync(p).size <= 1024 * 1024, relative(APP, p));
  });

  it('o .gitignore cobre o que não deve ser versionado', () => {
    const g = readFileSync(join(APP, '.gitignore'), 'utf8');
    for (const item of ['node_modules/', '.next/', '.open-next/', '.wrangler/', '.source/', 'content/tecnico/', 'content/produto/', '*.tsbuildinfo', '.dev.vars', '.env']) {
      assert.ok(g.split('\n').includes(item), `falta ${item}`);
    }
  });
});
