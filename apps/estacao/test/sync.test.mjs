import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { RAIZ, gerarTemporario, ler, listar } from './helpers.mjs';
import { SECOES, gerar, grupoDoc, lerRoadmap } from '../scripts/sync-content.mjs';

test('o sync gera uma página por spec, ADR e documento configurados', () => {
  const { saida, json } = gerarTemporario();
  const road = lerRoadmap(RAIZ);
  for (const s of SECOES) {
    assert.ok(existsSync(join(saida, 'conceitos', `${s.slug}.mdx`)) || existsSync(join(saida, 'conceitos', `${s.slug}.md`)), `seção sem página de conceito: ${s.slug}`);
    for (const id of s.specs) {
      assert.ok(road.specs[id], `spec ${id} fora do ROADMAP`);
      assert.ok(existsSync(join(saida, 'decisoes', 'specs', s.slug, `${id.split('/')[1]}.md`)), `sem página da spec ${id}`);
    }
    for (const d of s.docs) assert.ok(existsSync(join(saida, grupoDoc(d), `${d.slug}.md`)), `sem página de ${d.fonte}`);
  }
  assert.equal(json.specs.length, SECOES.reduce((n, s) => n + s.specs.length, 0));
});

test('todas as ADRs dos domínios do site viram página, menos as de modelo comercial', () => {
  const { saida, json } = gerarTemporario();
  let esperadas = 0;
  for (const dom of ['estacao', 'aplicativos', 'hardware', 'laboratorio', 'produto']) {
    const dir = join(RAIZ, 'docs/adr', dom);
    if (!existsSync(dir)) continue;
    for (const f of readdirSync(dir).filter((n) => n.endsWith('.md'))) {
      if (f.startsWith('modelo-comercial')) continue;
      esperadas++;
      assert.ok(existsSync(join(saida, 'decisoes', 'adr', dom, f)), `sem página da ADR ${dom}/${f}`);
    }
  }
  assert.equal(json.adrs.length, esperadas);
  for (const a of json.adrs) assert.notEqual(a.classe, 'outro', `status não classificado: ${a.id} (${a.status})`);
});

test('ADR proposta é sempre rotulada como proposta', () => {
  const { saida, json } = gerarTemporario();
  const propostas = json.adrs.filter((a) => a.classe === 'proposto');
  assert.ok(propostas.length > 0);
  for (const a of propostas) {
    const t = ler(join(saida, 'decisoes', 'adr', a.dominio, `${a.id.split('/')[1]}.md`));
    assert.match(t, /\*\*Proposta:\*\* ainda não é decisão/, `ADR ${a.id} sem rótulo de proposta`);
  }
  const indice = ler(join(saida, 'decisoes', 'index.mdx'));
  assert.match(indice, /Propostas \(ainda não são decisões\)/);
});

test('Workstation: a edição existe (Aceito) e o desenho é Proposto', () => {
  const { json, saida } = gerarTemporario();
  const w = json.edicoes.find((e) => e.nome === 'Workstation');
  assert.ok(w);
  const classes = Object.fromEntries(w.adrs.map((a) => [a.id, a.classe]));
  assert.equal(classes['estacao/quarta-edicao-workstation'], 'aceito');
  assert.equal(classes['estacao/edicao-workstation'], 'proposto');
  assert.deepEqual(json.edicoes.map((e) => e.nome), ['Lite', 'Comum', 'Escolar', 'Workstation']);
  const pag = ler(join(saida, 'conceitos', 'edicoes.mdx'));
  assert.match(pag, /Desenho técnico: \[Proposto\]/);
  assert.match(pag, /A edição existe: \[Aceito\]/);
});

test('cada spec traz o nível de prova do ROADMAP e nenhuma é "real" por engano', () => {
  const { json, saida } = gerarTemporario();
  const road = lerRoadmap(RAIZ);
  for (const s of json.specs) {
    assert.equal(s.nivel, road.specs[s.id].nivel);
    assert.notEqual(s.nivel, 'outro', `estado não classificado: ${s.id}`);
    const t = ler(join(saida, 'decisoes', 'specs', s.secao, `${s.id.split('/')[1]}.md`));
    assert.match(t, /\*\*Nível de prova/);
  }
  assert.equal(json.nenhumResultadoDeMaquinaReal, json.niveis.real === 0);
});

test('o sync é determinístico', () => {
  const a = gerarTemporario();
  const base = mkdtempSync(join(a.base, 'seg-'));
  gerar({ raiz: RAIZ, saida: join(base, 'docs'), dados: join(base, 'dados.json') });
  const lista = listar(a.saida);
  assert.equal(lista.length, listar(join(base, 'docs')).length);
  for (const p of lista) assert.equal(ler(p), ler(p.replace(a.saida, join(base, 'docs'))), p);
});
