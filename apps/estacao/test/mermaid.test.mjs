import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { APP, listar, ler } from './helpers.mjs';
import { converter } from '../scripts/sync-content.mjs';
import remarkMermaid from '../lib/remark-mermaid.mjs';

const FIXTURE = readFileSync(join(APP, 'test', 'fixtures', 'mermaid.md'), 'utf8');
const temModulos = existsSync(join(APP, 'node_modules', '@mdx-js'));
const temBuild = existsSync(join(APP, '.next', 'server', 'app', 'docs'));

/** Blocos de código da fixture como nós mdast (não precisa de node_modules). */
function arvoreDaFixture() {
  const children = [];
  for (const m of FIXTURE.matchAll(/```(\w+)\n([\s\S]*?)```/g)) children.push({ type: 'code', lang: m[1], value: m[2].replace(/\n$/, '') });
  children.unshift({ type: 'paragraph', children: [{ type: 'text', value: 'texto' }] });
  return { type: 'root', children };
}

test('a fixture tem um flowchart e um sequenceDiagram', () => {
  assert.match(FIXTURE, /```mermaid\nflowchart /);
  assert.match(FIXTURE, /```mermaid\nsequenceDiagram/);
  assert.match(FIXTURE, /\{com chaves\}/);
  assert.match(FIXTURE, /a < b > c/);
});

test('o plugin converte blocos mermaid em <Mermaid chart> e deixa outras linguagens intactas', () => {
  const arvore = arvoreDaFixture();
  remarkMermaid()(arvore);
  const nos = arvore.children;
  const mermaids = nos.filter((n) => n.type === 'mdxJsxFlowElement');
  assert.equal(mermaids.length, 2);
  for (const n of mermaids) {
    assert.equal(n.name, 'Mermaid');
    assert.equal(n.attributes.length, 1);
    assert.equal(n.attributes[0].name, 'chart');
    assert.equal(typeof n.attributes[0].value, 'string');
  }
  assert.ok(mermaids[0].attributes[0].value.includes('{com chaves}'));
  assert.ok(mermaids[0].attributes[0].value.includes('a < b > c?'));
  assert.ok(mermaids[1].attributes[0].value.startsWith('sequenceDiagram'));
  const sh = nos.find((n) => n.type === 'code');
  assert.ok(sh && sh.lang === 'sh' && sh.value.includes('isto não é diagrama'));
  assert.equal(nos[0].type, 'paragraph');
});

test('o plugin aceita o nome da linguagem em outra caixa e ignora blocos sem linguagem', () => {
  const arvore = { type: 'root', children: [{ type: 'code', lang: 'Mermaid', value: 'graph TD\nA-->B' }, { type: 'code', lang: null, value: 'x' }] };
  remarkMermaid()(arvore);
  assert.equal(arvore.children[0].name, 'Mermaid');
  assert.equal(arvore.children[1].type, 'code');
});

test('o sync mantém os blocos mermaid das fontes sem alterar o diagrama', () => {
  const ctx = { fonte: 'docs/teste.md', mapa: new Map(), refs: new Map(), aviso: () => {}, pagina: '/docs/teste' };
  const saida = converter(FIXTURE, ctx);
  const blocos = (t) => [...t.matchAll(/```mermaid\n([\s\S]*?)```/g)].map((m) => m[1]);
  assert.deepEqual(blocos(saida), blocos(FIXTURE));
  assert.equal(blocos(saida).length, 2);
});

test('o MDX compilado com o plugin aceita {, < e > no diagrama', { skip: !temModulos && 'sem node_modules' }, async () => {
  const { compile } = await import(join(APP, 'node_modules', '@mdx-js', 'mdx', 'index.js')).catch(() => import('@mdx-js/mdx'));
  const js = String(await compile(FIXTURE, { remarkPlugins: [remarkMermaid] }));
  assert.match(js, /_components\.Mermaid|Mermaid/);
  assert.ok(js.includes('{com chaves}'));
  assert.ok(!js.includes('```mermaid'));
});

test('o conteudo-manual com diagrama usa só blocos mermaid válidos e o como-funciona tem o fluxo do instalador', () => {
  const cf = ler(join(APP, 'conteudo-manual', 'produto', 'como-funciona.mdx'));
  const m = /```mermaid\n([\s\S]*?)```/.exec(cf);
  assert.ok(m, 'falta o diagrama em como-funciona');
  assert.match(m[1], /^flowchart /);
  for (const palavra of ['Sonda de hardware', 'Lite', 'Comum', 'Escolar', 'Workstation', 'Manifesto', 'Instalação', 'Primeiro boot']) assert.ok(m[1].includes(palavra), palavra);
});

test('o componente Mermaid fica no cliente, sem CDN, com strict, fallback e importação dinâmica', () => {
  const c = ler(join(APP, 'components', 'Mermaid.tsx'));
  assert.match(c, /^'use client'/);
  assert.match(c, /securityLevel: 'strict'/);
  assert.match(c, /await import\('mermaid'\)/);
  assert.ok(!/^import .* from 'mermaid'/m.test(c));
  assert.match(c, /<noscript>/);
  assert.match(c, /role="status"/);
  assert.match(c, /Ver código/);
  assert.ok(!/https?:\/\//.test(c), 'URL externa no componente');
  assert.match(ler(join(APP, 'source.config.ts')), /remarkMermaid/);
  assert.match(ler(join(APP, 'lib', 'mdx.tsx')), /Mermaid/);
});

test('depois do build, as páginas de /docs com mermaid têm o componente', { skip: !temBuild && 'sem build (.next)' }, () => {
  const fonte = listar(join(APP, 'content', 'docs'), (p) => p.endsWith('.mdx')).filter((p) => /```mermaid/.test(readFileSync(p, 'utf8')));
  if (fonte.length === 0) return; // nenhuma fonte tem diagrama ainda
  const htmls = listar(join(APP, '.next', 'server', 'app', 'docs'), (p) => p.endsWith('.html'));
  const comDiagrama = htmls.filter((p) => readFileSync(p, 'utf8').includes('data-mermaid'));
  assert.ok(comDiagrama.length >= 1, 'nenhuma página de /docs renderizou o componente');
  assert.ok(comDiagrama.length >= fonte.length, `${fonte.length} fonte(s) com diagrama, ${comDiagrama.length} página(s) renderizada(s)`);
});

test('depois do build, /como-funciona tem o componente Mermaid', { skip: !temBuild && 'sem build (.next)' }, () => {
  const p = join(APP, '.next', 'server', 'app', 'como-funciona.html');
  if (!existsSync(p)) return;
  assert.ok(readFileSync(p, 'utf8').includes('data-mermaid'));
  assert.ok(readFileSync(p, 'utf8').includes('<noscript>'));
});
