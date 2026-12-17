// Garante que nenhum evento produzido carrega URL completa, caminho, query, titulo ou valor de campo.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { dominioDaUrl } from '../src/psl.js';
import { classificarLogin } from '../src/login.js';
import { Agregador, JANELA_MS } from '../src/agregador.js';
import { prepararEventos, eventoSeguro } from '../src/nucleo.js';

const T0 = Date.UTC(2026, 0, 5, 10, 0, 0);
const SEGREDOS = ['segredo-token-123', 'maria.silva', 'minhasenha', 'Titulo Secreto da Pagina', '/caminho/sigiloso', 'q=busca-privada'];

function gerarEventos() {
  const urls = [
    'https://app.exemplo.com.br/caminho/sigiloso?token=segredo-token-123&q=busca-privada#maria.silva',
    'https://accounts.google.com/o/oauth2/v2/auth?client_id=maria.silva&state=segredo-token-123&redirect_uri=https%3A%2F%2Fapp.exemplo.com.br%2Fcaminho%2Fsigiloso%3Ftoken%3Dsegredo-token-123',
    'https://sso.prefeitura.gov.br/realms/x/protocol/openid-connect/auth?login_hint=maria.silva',
  ];
  const ag = new Agregador();
  for (const u of urls) {
    ag.registrar('saas.uso', dominioDaUrl(u), T0);
    const c = classificarLogin(u);
    if (c) ag.registrar('saas.login', c.destino || dominioDaUrl(u), T0, c.metodo);
  }
  ag.registrar('saas.login', 'exemplo.com.br', T0, 'senha');
  return prepararEventos(ag.fechar(T0 + JANELA_MS), ['exemplo.com.br']);
}

// CA3 gestao/extensao-navegador
test('eventos gerados so tem campos permitidos e nenhum dado sensivel', () => {
  const eventos = gerarEventos();
  assert.ok(eventos.length >= 4);
  const texto = JSON.stringify(eventos);
  for (const s of SEGREDOS) assert.ok(!texto.includes(s), `vazou: ${s}`);
  assert.ok(!/https?:|\/\/|\?|#|=|%[0-9a-f]{2}|@/i.test(texto.replace(/"janela_\w+":"[^"]+"/g, '')), 'padrao de URL no evento');
  for (const e of eventos) {
    assert.ok(eventoSeguro(e));
    assert.deepEqual(Object.keys(e).sort(), ['dados', 'tipo']);
    for (const k of Object.keys(e.dados)) assert.ok(['dominio', 'contagem', 'janela_inicio', 'janela_fim', 'metodo', 'aprovado'].includes(k), k);
    for (const k of ['url', 'caminho', 'path', 'query', 'titulo', 'title', 'valor', 'usuario', 'email']) assert.ok(!(k in e.dados));
  }
});

test('guarda recusa evento com URL, caminho, titulo, valor ou usuario', () => {
  const ok = { tipo: 'saas.uso', dados: { dominio: 'a.com', contagem: 1, janela_inicio: '2026-01-05T10:00:00.000Z', janela_fim: '2026-01-05T10:15:00.000Z' } };
  assert.ok(eventoSeguro(ok));
  const ruins = [
    { ...ok, dados: { ...ok.dados, url: 'https://a.com/x' } },
    { ...ok, dados: { ...ok.dados, titulo: 'x' } },
    { ...ok, dados: { ...ok.dados, valor: 'x' } },
    { ...ok, dados: { ...ok.dados, usuario: 'x' } },
    { ...ok, dados: { ...ok.dados, dominio: 'a.com/caminho' } },
    { ...ok, dados: { ...ok.dados, dominio: 'https://a.com' } },
    { ...ok, dados: { ...ok.dados, dominio: 'a.com?x=1' } },
    { ...ok, dados: { ...ok.dados, dominio: 'maria@a.com' } },
    { ...ok, dados: { ...ok.dados, contagem: '1' } },
    { ...ok, extra: 1 },
    { tipo: 'saas.login', dados: ok.dados }, // sem metodo valido
    { tipo: 'saas.login', dados: { ...ok.dados, metodo: 'maria' } },
    { tipo: 'inventario.hardware', dados: ok.dados },
  ];
  for (const r of ruins) assert.equal(eventoSeguro(r), false, JSON.stringify(r));
});

test('o codigo da extensao nao le valores de campos nem titulo', async () => {
  const { readFileSync } = await import('node:fs');
  const base = new URL('../src/', import.meta.url);
  const conteudo = readFileSync(new URL('conteudo.js', base), 'utf8');
  for (const proibido of ['.value', 'document.title', 'location.href', 'innerText', 'textContent =', 'FormData', 'localStorage', 'document.cookie']) {
    if (proibido === 'textContent =') continue; // o aviso escreve o proprio texto
    assert.ok(!conteudo.includes(proibido), `conteudo.js usa ${proibido}`);
  }
  const manifest = JSON.parse(readFileSync(new URL('../manifest.json', import.meta.url), 'utf8'));
  for (const p of ['cookies', 'identity', 'history', 'tabs', 'scripting', 'declarativeNetRequest']) {
    assert.ok(!manifest.permissions.includes(p), `permissao indevida: ${p}`);
  }
});
