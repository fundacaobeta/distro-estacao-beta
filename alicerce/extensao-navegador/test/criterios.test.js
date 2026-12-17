// Criterios de aceite de gestao/extensao-navegador verificados sem navegador e sem rede.
// O service worker (src/sw.js), o content script e o popup rodam em Node contra um `chrome` falso
// (armazenamento em memoria, mensagens nativas gravadas, DOM minimo). Nada abre porta de rede.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PLANO = path.resolve(RAIZ, '../../docs/specs/gestao/extensao-navegador/plan.md');
const T0 = Date.UTC(2026, 0, 5, 10, 0, 0);
const FUTURO = T0 + 3 * 3600 * 1000;

// ---------------------------------------------------------------- chrome falso
const ouvintes = {};
const estado = { local: {}, session: {}, managed: {}, nativas: [], abas: [], rede: [], configAgente: null, requestExtra: null };
const ouvinte = (nome) => ({ addListener: (fn, ...extra) => { (ouvintes[nome] ||= []).push(fn); if (nome === 'onBeforeRequest') estado.requestExtra = extra; } });
const area = (obj) => ({
  get: async (k) => {
    if (k === null || k === undefined) return structuredClone(estado[obj]);
    const chaves = Array.isArray(k) ? k : [k];
    return Object.fromEntries(chaves.filter((c) => c in estado[obj]).map((c) => [c, structuredClone(estado[obj][c])]));
  },
  set: async (o) => { Object.assign(estado[obj], structuredClone(o)); },
});
const managed = { get: async () => { if (estado.managed === null) throw new Error('sem politica'); return structuredClone(estado.managed); } };

globalThis.self = globalThis;
for (const n of ['fetch', 'XMLHttpRequest', 'WebSocket']) {
  globalThis[n] = function () { estado.rede.push(n); throw new Error('rede proibida no teste'); };
}
globalThis.chrome = {
  runtime: {
    id: 'ext-id', lastError: null,
    onMessage: ouvinte('runtime.onMessage'), onInstalled: ouvinte('onInstalled'), onStartup: ouvinte('onStartup'),
    sendNativeMessage(host, msg, cb) {
      estado.nativas.push({ host, msg: structuredClone(msg) });
      if (msg.op === 'config') cb(estado.configAgente || { v: 1, catalogo_aprovado: [], coleta: { saas: true } });
      else cb({ v: 1, ok: true });
    },
    sendMessage(msg) { estado.enviadoAoSw = msg; },
  },
  storage: { local: area('local'), session: area('session'), managed },
  alarms: { get: async () => ({}), create() {}, onAlarm: ouvinte('onAlarm') },
  webRequest: { onBeforeRequest: ouvinte('onBeforeRequest') },
  webNavigation: { onCommitted: ouvinte('onCommitted'), onCompleted: ouvinte('onCompleted') },
  tabs: { onRemoved: ouvinte('onRemoved'), sendMessage: async (id, m) => { estado.abas.push({ id, m }); } },
};
const dataReal = Date.now;
Date.now = () => T0 + 1000;
await import('../src/sw.js');
const sw = globalThis.__beta;

async function zerar(managedCfg = {}, configAgente = null) {
  await sw.config(false); // drena o que ficou na cadeia
  for (const k of Object.keys(estado.local)) delete estado.local[k];
  for (const k of Object.keys(estado.session)) delete estado.session[k];
  estado.managed = managedCfg;
  estado.configAgente = configAgente;
  estado.nativas.length = 0; estado.abas.length = 0; estado.rede.length = 0;
}
const acessar = (url, tabId = 1) => ouvintes.onCommitted.forEach((f) => f({ frameId: 0, tabId, url }));
const completar = (url, tabId = 1) => ouvintes.onCompleted.forEach((f) => f({ frameId: 0, tabId, url }));
const requisitar = (url, tabId = 1) => ouvintes.onBeforeRequest.forEach((f) => f({ type: 'main_frame', tabId, url }));
const fecharJanela = () => sw.ciclo(FUTURO);
const mensagensEventos = () => estado.nativas.filter((n) => n.msg.op === 'eventos').map((n) => n.msg);
const todosEventos = () => mensagensEventos().flatMap((m) => m.eventos);

// ---------------------------------------------------------------- DOM minimo
function noFalso(tag) {
  const n = { tag, filhos: [], attrs: {}, textContent: '', ouvintes: {} };
  n.setAttribute = (k, v) => { n.attrs[k] = v; };
  n.append = (...f) => { n.filhos.push(...f); };
  n.addEventListener = (ev, fn) => { n.ouvintes[ev] = fn; };
  n.attachShadow = () => { n.sombra = noFalso('shadow'); return n.sombra; };
  n.remove = () => { n.removido = true; };
  n.replaceChildren = () => { n.filhos = []; };
  return n;
}
function texto(n) { return [n.textContent, ...n.filhos.map(texto)].join(' '); }

async function carregarConteudo() {
  const doc = noFalso('document');
  doc.documentElement = noFalso('html');
  doc.getElementById = (id) => doc.documentElement.filhos.find((f) => f.id === id) || null;
  doc.createElement = noFalso;
  const ouv = {};
  doc.addEventListener = (ev, fn) => { ouv[ev] = fn; };
  globalThis.document = doc;
  let aoReceber;
  const original = globalThis.chrome.runtime;
  globalThis.chrome.runtime = { ...original, onMessage: { addListener: (f) => { aoReceber = f; } } };
  await import(pathToFileURL(path.join(RAIZ, 'src/conteudo.js')).href + '?n=' + Math.random());
  globalThis.chrome.runtime = original;
  return { doc, ouv, aoReceber };
}

// ---------------------------------------------------------------- CA4
// CA4 gestao/extensao-navegador
// Senha, oauth e sso saem com o metodo certo, o valor digitado nao aparece em evento nem em
// armazenamento. Pagina sem sinal de autenticacao nao gera saas.login; `desconhecido` so com sinal
// de autenticacao nao classificavel (testes logo abaixo).
test('CA4: login por senha, oauth e sso; valor digitado nunca aparece', async () => {
  await zerar({});
  const VALOR = 'S3nh4-Digitada-9x';
  const { ouv } = await carregarConteudo();

  // formulario de senha: o content script avisa so o fato "senha"
  const form = noFalso('form');
  form.querySelector = (seletor) => (/password/i.test(seletor) ? { type: 'password', value: VALOR } : null);
  ouv.submit({ target: form });
  assert.deepEqual(estado.enviadoAoSw, { t: 'senha' });
  assert.ok(!JSON.stringify(estado.enviadoAoSw).includes(VALOR));
  ouvintes['runtime.onMessage'].forEach((f) => f(estado.enviadoAoSw, { id: 'ext-id', tab: { url: `https://app.exemplo.com.br/entrar?senha=${VALOR}` } }));

  // oauth e sso por redirecionamento
  requisitar(`https://accounts.google.com/o/oauth2/v2/auth?client_id=c&state=${VALOR}&redirect_uri=https%3A%2F%2Fapp.outro.com.br%2Fcb`, 2);
  requisitar(`https://sso.prefeitura.gov.br/realms/x/protocol/openid-connect/auth?login_hint=${VALOR}`, 3);
  // pagina sem sinal de login
  acessar('https://www.semlogin.org.br/pagina', 4);
  requisitar('https://www.semlogin.org.br/pagina', 4);
  await fecharJanela();

  const eventos = todosEventos();
  const metodos = Object.fromEntries(eventos.filter((e) => e.tipo === 'saas.login').map((e) => [e.dados.dominio, e.dados.metodo]));
  assert.equal(metodos['exemplo.com.br'], 'senha');
  assert.equal(metodos['outro.com.br'], 'oauth');
  assert.equal(metodos['prefeitura.gov.br'], 'sso');
  for (const lugar of [JSON.stringify(estado.nativas), JSON.stringify(estado.local), JSON.stringify(estado.session)]) {
    assert.ok(!lugar.includes(VALOR), 'o valor digitado vazou');
  }
  assert.ok(!/\.value\b/.test(fs.readFileSync(path.join(RAIZ, 'src/conteudo.js'), 'utf8')), 'o content script nunca le .value');
});

test('CA4: pagina sem sinal de autenticacao gera so saas.uso, nunca saas.login', async () => {
  await zerar({});
  acessar('https://www.semlogin.org.br/pagina', 4);
  requisitar('https://www.semlogin.org.br/pagina', 4);
  await fecharJanela();
  const ev = todosEventos().filter((e) => e.dados.dominio === 'semlogin.org.br');
  assert.deepEqual(ev.map((e) => e.tipo), ['saas.uso']);
});

test('CA4: sinal de autenticacao nao classificavel gera desconhecido', async () => {
  await zerar({});
  const { ouv } = await carregarConteudo();
  const sobreSinal = (sel) => (/autocomplete/i.test(sel) ? { type: 'text' } : null);

  // formulario sem campo de senha, com autocomplete=username/one-time-code
  const form = noFalso('form');
  form.querySelector = (sel) => (/type="password"/i.test(sel) ? null : sobreSinal(sel));
  ouv.submit({ target: form });
  assert.deepEqual(estado.enviadoAoSw, { t: 'login-desconhecido' });
  ouvintes['runtime.onMessage'].forEach((f) => f(estado.enviadoAoSw, { id: 'ext-id', tab: { url: 'https://portal.sinal.org.br/entrar' } }));

  // formulario comum, sem sinal: nada e enviado
  estado.enviadoAoSw = undefined;
  const comum = noFalso('form');
  comum.querySelector = () => null;
  ouv.submit({ target: comum });
  assert.equal(estado.enviadoAoSw, undefined);

  // redirecionamento para endpoint de autorizacao nao reconhecido
  requisitar('https://auth.idp-novo.org.br/authorize?response_type=code', 5);
  await fecharJanela();
  const m = Object.fromEntries(todosEventos().filter((e) => e.tipo === 'saas.login').map((e) => [e.dados.dominio, e.dados.metodo]));
  assert.equal(m['sinal.org.br'], 'desconhecido');
  assert.equal(m['idp-novo.org.br'], 'desconhecido');
});

// ---------------------------------------------------------------- CA5
// CA5 gestao/extensao-navegador
test('CA5: 1000 acessos ao mesmo dominio em 15 min geram um evento com contagem 1000; nenhuma mensagem passa de 256', async () => {
  await zerar({});
  for (let i = 0; i < 1000; i++) acessar(`https://app.exemplo.com.br/p/${i}`);
  await fecharJanela();
  const usos = todosEventos().filter((e) => e.tipo === 'saas.uso');
  assert.equal(usos.length, 1);
  assert.equal(usos[0].dados.contagem, 1000);
  assert.equal(usos[0].dados.dominio, 'exemplo.com.br');

  await zerar({});
  for (let i = 0; i < 600; i++) acessar(`https://s${i}.com/`);
  await fecharJanela();
  const msgs = mensagensEventos();
  assert.equal(todosEventos().length, 600);
  assert.ok(msgs.length >= 3);
  for (const m of msgs) assert.ok(m.eventos.length <= 256, `mensagem com ${m.eventos.length} eventos`);
});

// ---------------------------------------------------------------- CA6
// CA6 gestao/extensao-navegador (parcial)
// Parcial: sem navegador nao ha captura de trafego. O teste roda o service worker com fetch,
// XMLHttpRequest e WebSocket trocados por armadilhas, varre o codigo-fonte atras de qualquer API de
// rede e confere que o manifesto nao declara canal de saida alem da mensagem nativa.
test('CA6: a extensao nao faz requisicao de rede propria', async () => {
  await zerar({});
  acessar('https://app.exemplo.com.br/');
  requisitar('https://accounts.google.com/o/oauth2/v2/auth?client_id=c&redirect_uri=https%3A%2F%2Fa.com.br%2F');
  await fecharJanela();
  assert.deepEqual(estado.rede, []);

  const fontes = [...arquivosJs('src'), ...arquivosJs('popup')].filter((f) => !f.endsWith('psl-data.js'));
  const proibido = /\b(fetch|XMLHttpRequest|WebSocket|EventSource|sendBeacon|importScripts)\b|new\s+Image\s*\(/;
  for (const f of fontes) assert.ok(!proibido.test(semComentarios(fs.readFileSync(f, 'utf8'))), `API de rede em ${f}`);

  const manifest = JSON.parse(fs.readFileSync(path.join(RAIZ, 'manifest.json'), 'utf8'));
  assert.ok(!('externally_connectable' in manifest));
  for (const p of manifest.permissions) assert.ok(!/declarativeNetRequest|webRequestBlocking|proxy|debugger/.test(p), p);
});

// ---------------------------------------------------------------- CA7
// CA7 gestao/extensao-navegador
test('CA7: o catalogo da politica prevalece; o aviso so sai com AvisoNaoAprovado; a navegacao nunca e interrompida', async () => {
  const agente = { v: 1, catalogo_aprovado: ['doagente.com'], coleta: { saas: true } };
  await zerar({ CatalogoAprovado: ['dapolitica.com'] }, agente);
  await sw.config(true);
  acessar('https://www.dapolitica.com/'); acessar('https://www.doagente.com/');
  await fecharJanela();
  const aprov = Object.fromEntries(todosEventos().map((e) => [e.dados.dominio, e.dados.aprovado]));
  assert.deepEqual(aprov, { 'dapolitica.com': true, 'doagente.com': false });

  // sem politica de catalogo, vale o do agente
  await zerar({}, agente);
  await sw.config(true);
  acessar('https://www.doagente.com/');
  await fecharJanela();
  assert.equal(todosEventos()[0].dados.aprovado, true);

  // aviso: so com AvisoNaoAprovado verdadeiro e dominio fora do catalogo
  await zerar({ CatalogoAprovado: ['dapolitica.com'] });
  completar('https://www.fora.com/', 7); await sw.config(false);
  assert.equal(estado.abas.length, 0, 'sem AvisoNaoAprovado nao ha aviso');
  await zerar({ CatalogoAprovado: ['dapolitica.com'], AvisoNaoAprovado: true });
  completar('https://www.dapolitica.com/', 7); await sw.config(false);
  assert.equal(estado.abas.length, 0, 'dominio aprovado nao recebe aviso');
  completar('https://www.fora.com/', 7); await sw.config(false);
  assert.deepEqual(estado.abas, [{ id: 7, m: { t: 'aviso', dominio: 'fora.com' } }]);

  // o content script mostra o aviso sem bloquear: so um banner com botao "Entendi"
  const { doc, aoReceber } = await carregarConteudo();
  aoReceber({ t: 'aviso', dominio: 'fora.com' }, { id: 'ext-id' });
  const banner = doc.documentElement.filhos.find((f) => f.id === 'beta-aviso-saas');
  assert.ok(banner && texto(banner.sombra).includes('fora.com'));
  aoReceber({ t: 'aviso', dominio: 'fora.com' }, { id: 'outra-extensao' }); // remetente de fora e ignorado

  // nunca interrompe: webRequest so observa e o manifesto nao pede webRequestBlocking
  assert.deepEqual(estado.requestExtra[0], { urls: ['http://*/*', 'https://*/*'], types: ['main_frame'] });
  assert.equal(estado.requestExtra.length, 1, 'sem extraInfoSpec `blocking`');
  const manifest = JSON.parse(fs.readFileSync(path.join(RAIZ, 'manifest.json'), 'utf8'));
  assert.ok(!manifest.permissions.includes('webRequestBlocking'));
});

// ---------------------------------------------------------------- CA8
// CA8 gestao/extensao-navegador
test('CA8: com ColetaSaas falso, zero mensagens `eventos` em 1000 acessos', async () => {
  await zerar({ ColetaSaas: false });
  for (let i = 0; i < 1000; i++) acessar(`https://app.exemplo.com.br/p/${i}`);
  await fecharJanela();
  assert.equal(mensagensEventos().length, 0);
  assert.deepEqual(estado.local.fila ?? [], []);
  assert.deepEqual(estado.local.agregado ?? {}, {});
});

// ---------------------------------------------------------------- CA9
// CA9 gestao/extensao-navegador (parcial)
// O estado do popup muda com a politica (testado com DOM falso), o texto de transparencia existe
// e o contato do encarregado vem da politica gerenciada (teste logo abaixo). DOM falso, sem navegador.
test('CA9: o popup mostra o texto de transparencia e o estado muda com a politica', async () => {
  const html = fs.readFileSync(path.join(RAIZ, 'popup/popup.html'), 'utf8');
  for (const trecho of ['O que é coletado', 'O que nunca é coletado', 'LGPD', 'encarregado (DPO)']) assert.ok(html.includes(trecho), trecho);

  async function abrirPopup(politica) {
    await zerar(politica);
    const dl = noFalso('dl'); const ul = noFalso('ul');
    const doc = noFalso('document');
    doc.getElementById = (id) => ({ situacao: dl, encarregado: noFalso('dl'), pendentes: ul }[id]);
    doc.createElement = noFalso;
    globalThis.document = doc;
    await import(pathToFileURL(path.join(RAIZ, 'popup/popup.js')).href + '?n=' + Math.random());
    await new Promise((r) => setTimeout(r, 20));
    const itens = dl.filhos.map((f) => f.textContent);
    const par = {}; for (let i = 0; i < itens.length; i += 2) par[itens[i]] = itens[i + 1];
    return par;
  }
  const ligada = await abrirPopup({});
  const desligada = await abrirPopup({ ColetaSaas: false, AvisoNaoAprovado: true, CatalogoAprovado: ['a.com', 'b.com'] });
  assert.equal(ligada['Coleta ativa'], 'sim');
  assert.equal(desligada['Coleta ativa'], 'não');
  assert.equal(desligada['Aviso em não aprovado'], 'sim');
  assert.equal(desligada['Lista de aprovados'], '2 domínio(s)');
});

test('CA9: o popup mostra o contato do encarregado da politica, ou diz que a TI nao configurou', async () => {
  async function dpo(politica) {
    await zerar(politica);
    const dl = noFalso('dl'); const dpoDl = noFalso('dl'); const ul = noFalso('ul');
    const doc = noFalso('document');
    doc.getElementById = (id) => ({ situacao: dl, encarregado: dpoDl, pendentes: ul }[id]);
    doc.createElement = noFalso;
    globalThis.document = doc;
    await import(pathToFileURL(path.join(RAIZ, 'popup/popup.js')).href + '?n=' + Math.random());
    await new Promise((r) => setTimeout(r, 20));
    return dpoDl.filhos.map((f) => f.textContent);
  }
  const html = fs.readFileSync(path.join(RAIZ, 'popup/popup.html'), 'utf8');
  assert.ok(html.includes('id="encarregado"'));
  assert.ok(!/@|tel:/.test(html), 'o contato vem da politica, nao do HTML');
  const com = await dpo({ ContatoEncarregado: { Email: 'dpo@prefeitura.exemplo.gov.br', Telefone: '+55 31 0000-0000', Endereco: 'Rua A, 1' } });
  assert.deepEqual(com, ['E-mail', 'dpo@prefeitura.exemplo.gov.br', 'Telefone', '+55 31 0000-0000', 'Endereço', 'Rua A, 1']);
  assert.deepEqual(await dpo({ ContatoEncarregado: { Email: 'so@email.gov.br' } }), ['E-mail', 'so@email.gov.br']);
  for (const politica of [{}, { ContatoEncarregado: {} }, { ContatoEncarregado: { Email: '  ' } }, { ContatoEncarregado: 'texto' }]) {
    assert.deepEqual(await dpo(politica), ['Contato', 'contato não configurado pela TI']);
  }
});

// ---------------------------------------------------------------- CA12
// CA12 gestao/extensao-navegador
function permissoesSemJustificativa(manifest, plano) {
  const secao = plano.split('### 3.3')[1].split('\n### ')[0];
  const linhas = secao.split('\n').filter((l) => l.startsWith('|')).slice(2);
  const celulas = linhas.map((l) => l.split('|')[1]);
  const faltam = [];
  const exigidas = [...(manifest.permissions || []), ...(manifest.optional_permissions || [])];
  for (const p of exigidas) if (!celulas.some((c) => c.includes('`' + p + '`'))) faltam.push(p);
  if ((manifest.host_permissions || []).length && !celulas.some((c) => c.includes('`host_permissions`'))) faltam.push('host_permissions');
  if ((manifest.content_scripts || []).length && !celulas.some((c) => /content script/.test(c))) faltam.push('content_scripts');
  return faltam;
}
test('CA12: cada permissao do manifesto tem linha de justificativa no plan.md e uma nova reprova', () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(RAIZ, 'manifest.json'), 'utf8'));
  const plano = fs.readFileSync(PLANO, 'utf8');
  assert.deepEqual(permissoesSemJustificativa(manifest, plano), []);
  const com = { ...manifest, permissions: [...manifest.permissions, 'history'] };
  assert.deepEqual(permissoesSemJustificativa(com, plano), ['history']);
  const comOpcional = { ...manifest, optional_permissions: ['cookies'] };
  assert.deepEqual(permissoesSemJustificativa(comOpcional, plano), ['cookies']);
});

// ---------------------------------------------------------------- CA13
// CA13 gestao/extensao-navegador
function arquivosJs(sub) {
  const dir = path.join(RAIZ, sub);
  return fs.readdirSync(dir).filter((f) => f.endsWith('.js')).map((f) => path.join(dir, f));
}
function semComentarios(codigo) {
  return codigo.replace(/\/\*[\s\S]*?\*\//g, '').replace(/(^|[^:'"\w])\/\/.*$/gm, '$1');
}
const PROIBIDO_DINAMICO = /(?<![\w.$])eval\s*\(|new\s+Function\b|(?<![\w.$])Function\s*\(|(?<![\w.$])import\s*\(|importScripts\s*\(|setTimeout\s*\(\s*['"`]/;
test('CA13: o codigo nao usa eval, new Function nem import() dinamico', () => {
  const arquivos = [...arquivosJs('src'), ...arquivosJs('popup')];
  assert.ok(arquivos.length >= 8);
  for (const f of arquivos) assert.ok(!PROIBIDO_DINAMICO.test(semComentarios(fs.readFileSync(f, 'utf8'))), `codigo dinamico em ${f}`);
  // a busca acha o que deve achar
  for (const ruim of ["eval('1')", 'new Function("x")', "await import('https://x.com/a.js')", 'importScripts("a.js")']) {
    assert.ok(PROIBIDO_DINAMICO.test(ruim), ruim);
  }
  assert.ok(!PROIBIDO_DINAMICO.test("import { a } from './b.js'; // eval( ) so em comentario".replace(/\/\/.*/, '')));
  // o HTML do popup so carrega script do proprio pacote
  const html = fs.readFileSync(path.join(RAIZ, 'popup/popup.html'), 'utf8');
  for (const m of html.matchAll(/<script[^>]*src="([^"]+)"/g)) assert.ok(!/^https?:|^\/\//.test(m[1]), m[1]);
  assert.ok(!/<script(?![^>]*src=)[^>]*>/.test(html), 'script inline');
});

test.after(() => { Date.now = dataReal; });
