import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Agregador, JANELA_MS } from '../src/agregador.js';
import { enfileirar, lotes, aprovado, mesclarConfig, prepararEventos } from '../src/nucleo.js';

const T0 = Date.UTC(2026, 0, 5, 10, 0, 0); // multiplo de 15 min

test('agrega contagens na mesma janela de 15 min', () => {
  const a = new Agregador();
  a.registrar('saas.uso', 'exemplo.com', T0 + 1000);
  a.registrar('saas.uso', 'exemplo.com', T0 + JANELA_MS - 1);
  a.registrar('saas.uso', 'exemplo.com', T0 + JANELA_MS); // proxima janela
  a.registrar('saas.uso', 'outro.com', T0 + 5);
  assert.deepEqual(a.fechar(T0 + JANELA_MS), [
    { tipo: 'saas.uso', dados: { dominio: 'exemplo.com', contagem: 2, janela_inicio: '2026-01-05T10:00:00.000Z', janela_fim: '2026-01-05T10:15:00.000Z' } },
    { tipo: 'saas.uso', dados: { dominio: 'outro.com', contagem: 1, janela_inicio: '2026-01-05T10:00:00.000Z', janela_fim: '2026-01-05T10:15:00.000Z' } },
  ]);
  assert.equal(a.fechar(T0 + JANELA_MS).length, 0, 'ja fechadas nao repetem');
  assert.equal(a.fechar(T0 + 2 * JANELA_MS).length, 1, 'a janela seguinte fecha depois');
});

test('janela aberta nao fecha', () => {
  const a = new Agregador();
  a.registrar('saas.uso', 'exemplo.com', T0);
  assert.equal(a.fechar(T0 + JANELA_MS - 1).length, 0);
});

test('login agrega por metodo e leva o campo metodo', () => {
  const a = new Agregador();
  a.registrar('saas.login', 'exemplo.com', T0, 'senha');
  a.registrar('saas.login', 'exemplo.com', T0, 'senha');
  a.registrar('saas.login', 'exemplo.com', T0, 'oauth');
  const r = a.fechar(T0 + JANELA_MS);
  assert.equal(r.length, 2);
  assert.deepEqual(r.map((e) => [e.dados.metodo, e.dados.contagem]).sort(), [['oauth', 1], ['senha', 2]]);
});

test('estado exportado e restaurado (service worker reinicia)', () => {
  const a = new Agregador();
  a.registrar('saas.uso', 'exemplo.com', T0);
  const b = new Agregador(JSON.parse(JSON.stringify(a.exportar())));
  b.registrar('saas.uso', 'exemplo.com', T0);
  assert.equal(b.fechar(T0 + JANELA_MS)[0].dados.contagem, 2);
});

test('catalogo: igual ou subdominio, nunca sufixo de texto', () => {
  assert.equal(aprovado('exemplo.com', ['exemplo.com']), true);
  assert.equal(aprovado('app.exemplo.com', ['exemplo.com']), true);
  assert.equal(aprovado('malexemplo.com', ['exemplo.com']), false);
});

test('config: politica prevalece no catalogo; qualquer lado desliga a coleta; aviso padrao desligado', () => {
  const agente = { catalogo_aprovado: ['a.com'], coleta: { saas: true } };
  assert.deepEqual(mesclarConfig({}, agente), { catalogo: ['a.com'], coleta: true, aviso: false });
  assert.deepEqual(mesclarConfig({ CatalogoAprovado: ['B.com', 'lixo!'], AvisoNaoAprovado: true }, agente), { catalogo: ['b.com'], coleta: true, aviso: true });
  assert.equal(mesclarConfig({ ColetaSaas: false }, agente).coleta, false);
  assert.equal(mesclarConfig({}, { coleta: { saas: false } }).coleta, false);
  assert.deepEqual(mesclarConfig(undefined, undefined), { catalogo: null, coleta: true, aviso: false });
});

test('prepararEventos marca aprovado so com catalogo', () => {
  const ev = [{ tipo: 'saas.uso', dados: { dominio: 'a.com', contagem: 1, janela_inicio: '2026-01-05T10:00:00.000Z', janela_fim: '2026-01-05T10:15:00.000Z' } }];
  assert.equal(prepararEventos(ev, ['a.com'])[0].dados.aprovado, true);
  assert.equal(prepararEventos(ev, ['b.com'])[0].dados.aprovado, false);
  assert.equal('aprovado' in prepararEventos(ev, null)[0].dados, false);
});

test('fila com limite descarta os mais antigos; lotes de ate 256', () => {
  assert.deepEqual(enfileirar([1, 2, 3], [4, 5], 4), [2, 3, 4, 5]);
  const l = lotes(Array.from({ length: 600 }, (_, i) => i));
  assert.deepEqual(l.map((x) => x.length), [256, 256, 88]);
});

test('login desconhecido e um metodo como os outros: nao e suprimido pelo agregador', () => {
  const ag = new Agregador();
  ag.registrar('saas.login', 'a.com', T0, 'desconhecido');
  ag.registrar('saas.login', 'a.com', T0, 'senha');
  ag.registrar('saas.login', 'b.com', T0, 'desconhecido');
  const r = ag.fechar(T0 + 2 * JANELA_MS).map((e) => `${e.dados.dominio}:${e.dados.metodo}`);
  assert.deepEqual(r, ['a.com:desconhecido', 'a.com:senha', 'b.com:desconhecido']);
});
