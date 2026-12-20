import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { APP, RAIZ, gerarTemporario, ler, listar, rotasValidas } from './helpers.mjs';
import { PRODUTO, VERSAO_PADRAO, lerNovidades, lerVersao } from '../scripts/sync-content.mjs';

const menu = JSON.parse(ler(join(APP, 'lib', 'menu.json'))).itens;

test('o menu principal só tem páginas de produto, sem ADR, spec nem documentação técnica', () => {
  assert.ok(menu.length >= 8);
  for (const i of menu) {
    assert.ok(!/\bADRs?\b|spec/i.test(i.texto), `menu com termo técnico: ${i.texto}`);
    assert.ok(!i.url.startsWith('/tecnico') && !/adr|spec/i.test(i.url), `menu aponta para a documentação técnica: ${i.url}`);
  }
  for (const nome of ['O produto', 'Como funciona', 'Edições', 'Segurança e privacidade', 'Testar', 'Estado e roteiro', 'Perguntas', 'Participar']) {
    assert.ok(menu.some((i) => i.texto === nome), `falta no menu: ${nome}`);
  }
});

test('cada item do menu e a documentação técnica existem', () => {
  const { saida, produto } = gerarTemporario();
  const rotas = rotasValidas(saida, produto);
  for (const i of menu) assert.ok(rotas.has(i.url), `menu aponta para rota inexistente: ${i.url}`);
  assert.ok(rotas.has('/tecnico'), '/tecnico não existe');
  assert.ok(existsSync(join(APP, 'app', 'tecnico', '[[...slug]]', 'page.tsx')));
});

test('o rodapé e a página Estado levam link discreto para /tecnico', () => {
  assert.match(ler(join(APP, 'components', 'SiteFooter.tsx')), /href="\/tecnico"/);
  const { produto } = gerarTemporario();
  assert.match(ler(join(produto, 'estado.mdx')), /\]\(\/tecnico\/estado-do-projeto\)/);
});

test('todas as páginas de produto existem e a home não despeja tabela', () => {
  const { produto } = gerarTemporario();
  for (const n of PRODUTO) assert.ok(existsSync(join(produto, `${n}.mdx`)), n);
  const home = ler(join(APP, 'app', '(site)', 'page.tsx'));
  assert.ok(!/dados\.adrs|dados\.specs|<table/.test(home), 'a home lista ADRs ou specs');
});

test('as páginas de produto não usam marcador sem preencher e citam só selos de specs do ROADMAP', () => {
  const { produto, json } = gerarTemporario();
  const ids = new Set(json.roadmap.map((r) => r.id));
  for (const p of listar(produto)) {
    const t = ler(p);
    assert.ok(!/@@/.test(t), `${p}: marcador sem preencher`);
    for (const m of t.matchAll(/<Selo spec="([^"]+)"/g)) assert.ok(ids.has(m[1]), `${p}: Selo com spec fora do ROADMAP: ${m[1]}`);
  }
});

test('o texto de produto diz o estágio: contêiner, nenhuma máquina real, sem download', () => {
  const { produto } = gerarTemporario();
  assert.match(ler(join(produto, 'estado.mdx')), /ainda sem máquina real/);
  assert.match(ler(join(produto, 'testar.mdx')), /Não há imagem nem pendrive para baixar/);
  assert.match(ler(join(produto, 'produto.mdx')), /Betim é o ambiente de homologação/);
});

test('a versão vem de VERSION quando existe e a constante cobre a ausência', () => {
  const { json, versaoJson, produto } = gerarTemporario();
  const doArquivo = existsSync(join(RAIZ, 'VERSION')) ? ler(join(RAIZ, 'VERSION')).trim() : VERSAO_PADRAO;
  assert.equal(json.versao, doArquivo);
  assert.equal(JSON.parse(ler(versaoJson)).versao, doArquivo);
  assert.match(ler(join(produto, 'estado.mdx')), new RegExp(`Versão ${doArquivo.replace(/\./g, '\\.')}`));
  assert.equal(lerVersao(join(APP, 'test')).versao, VERSAO_PADRAO);
});

test('as novidades da versão saem de docs/RELEASE-<versao>.md, ou o site diz que não há', () => {
  const { json, produto } = gerarTemporario();
  const estado = ler(join(produto, 'estado.mdx'));
  const arquivo = join(RAIZ, `docs/RELEASE-${json.versao}.md`);
  if (existsSync(arquivo)) {
    assert.match(estado, /Texto completo: \[docs\/RELEASE-/);
    assert.ok(lerNovidades(RAIZ, json.versao, { raiz: RAIZ, mapa: new Map(), refs: new Map(), aviso() {} }).texto.length > 50);
  } else {
    assert.match(estado, /não tem notas de lançamento/);
  }
  assert.equal(lerNovidades(join(APP, 'test'), '9.9.9', {}), null);
});

test('o rodapé mostra a versão lida de lib/versao.json', () => {
  const t = ler(join(APP, 'components', 'SiteFooter.tsx'));
  assert.match(t, /VERSAO/);
  assert.match(ler(join(APP, 'lib', 'versao.ts')), /versao\.json/);
});

test('acessibilidade: prefers-reduced-motion e foco visível no CSS', () => {
  const css = ler(join(APP, 'app', 'global.css'));
  assert.match(css, /prefers-reduced-motion: reduce/);
  assert.match(css, /:focus-visible/);
});
