import { test } from 'node:test';
import assert from 'node:assert/strict';
import { RAIZ, gerarTemporario, ler } from './helpers.mjs';
import { lerRoadmap } from '../scripts/sync-content.mjs';
import { join } from 'node:path';

test('o JSON de dados tem edições, specs e ADRs com status', () => {
  const { json, dados } = gerarTemporario();
  const lido = JSON.parse(ler(dados));
  assert.deepEqual(Object.keys(lido).sort(), Object.keys(json).sort());
  assert.ok(lido.edicoes.length === 4);
  assert.ok(lido.specs.length > 0 && lido.adrs.length > 0);
  for (const a of lido.adrs) {
    assert.ok(a.status && a.rotulo && a.pagina.startsWith('/docs/decisoes/adr/'), a.id);
  }
  for (const s of lido.specs) assert.ok(s.nivel && s.estado && s.fonte.startsWith('docs/specs/'), s.id);
});

test('as contagens por nível batem com o ROADMAP', () => {
  const { json } = gerarTemporario();
  const road = lerRoadmap(RAIZ);
  const total = Object.keys(road.specs).length;
  assert.equal(Object.values(json.niveis).reduce((a, b) => a + b, 0), total);
  assert.ok(total >= 30);
});

test('o ROADMAP da fonte ainda diz que não há resultado de máquina real, ou o site muda de frase', () => {
  const { json } = gerarTemporario();
  const roadmap = ler(join(RAIZ, 'docs/specs/ROADMAP.md'));
  if (json.nenhumResultadoDeMaquinaReal) assert.match(roadmap, /Nenhum resultado do repositório vem de máquina real/);
});
