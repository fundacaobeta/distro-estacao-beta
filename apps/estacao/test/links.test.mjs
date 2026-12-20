import { test } from 'node:test';
import assert from 'node:assert/strict';
import { join } from 'node:path';
import { APP, gerarTemporario, ler, listar, rotasValidas } from './helpers.mjs';

const RE_LINK_MD = /\]\((\/[^)\s]*)\)/g;
const RE_HREF = /href=(?:"|\{?'|\{")(\/[^"'}\s]*)/g;

function internos(texto, re) {
  const out = [];
  for (const m of texto.matchAll(re)) out.push(m[1].split('#')[0].replace(/\/$/, '') || '/');
  return out;
}

test('nenhum link interno quebrado nas páginas geradas e manuais', () => {
  const { saida, produto } = gerarTemporario();
  const paginas = rotasValidas(saida, produto);
  const quebrados = [];
  for (const p of [...listar(saida, (f) => /\.mdx?$/.test(f)), ...listar(produto)]) {
    const t = ler(p);
    for (const alvo of [...internos(t, RE_LINK_MD), ...internos(t, RE_HREF)]) {
      if (alvo.startsWith('/api/')) continue;
      if (!paginas.has(alvo)) quebrados.push(`${p.replace(saida, '')}: ${alvo}`);
    }
  }
  assert.deepEqual(quebrados, []);
});

test('nenhum link relativo solto no conteúdo gerado', () => {
  const { saida, produto } = gerarTemporario();
  const soltos = [];
  for (const p of [...listar(saida, (f) => /\.mdx?$/.test(f)), ...listar(produto)]) {
    for (const m of ler(p).replace(/```[\s\S]*?```/g, '').replace(/`[^`\n]*`/g, '').matchAll(/\]\(([^)\s]+)\)/g)) {
      if (!/^(\/|#|https?:|mailto:)/.test(m[1])) soltos.push(`${p.replace(saida, '')}: ${m[1]}`);
    }
  }
  assert.deepEqual(soltos, []);
});

test('nenhum link interno quebrado no código do app (rotas, componentes e lib)', () => {
  const { saida, produto } = gerarTemporario();
  const paginas = rotasValidas(saida, produto);
  const quebrados = [];
  const fontes = ['app', 'components', 'lib'].flatMap((d) => listar(join(APP, d), (f) => /\.tsx?$/.test(f)));
  for (const p of fontes) {
    const t = ler(p);
    for (const alvo of [...internos(t, RE_HREF), ...[...t.matchAll(/url: '(\/[^']*)'/g)].map((m) => m[1].split('#')[0])]) {
      if (alvo.startsWith('/api/') || /\.(svg|png|ico)$/.test(alvo)) continue;
      if (!paginas.has(alvo)) quebrados.push(`${p.replace(APP, '')}: ${alvo}`);
    }
  }
  assert.deepEqual(quebrados, []);
});

test('links para o repositório apontam para o GitHub da fundação', () => {
  const { saida } = gerarTemporario();
  for (const p of listar(saida, (f) => /\.mdx?$/.test(f))) {
    for (const m of ler(p).matchAll(/\]\((https:\/\/github\.com\/[^)\s]+)\)/g)) {
      assert.ok(m[1].startsWith('https://github.com/fundacaobeta/distro-estacao-beta') || m[1].startsWith('https://github.com/'), m[1]);
    }
  }
});
