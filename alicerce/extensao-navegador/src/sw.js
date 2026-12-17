// Service worker (Chromium) / event page (Firefox). Todo estado fica em storage.local, porque o
// worker do MV3 e encerrado a qualquer momento.
import { dominioDaUrl } from './psl.js';
import { classificarLogin } from './login.js';
import { Agregador } from './agregador.js';
import { HOST_NATIVO, aprovado, enfileirar, lotes, mesclarConfig, prepararEventos } from './nucleo.js';

const ALARME = 'beta-ciclo';
const CONFIG_VALIDADE_MS = 10 * 60 * 1000;
const DEDUP_LOGIN_MS = 30 * 1000;
const api = chrome;

// Executa tarefas de uma em uma para nao perder contagens em escritas concorrentes.
let cadeia = Promise.resolve();
const serial = (fn) => (cadeia = cadeia.then(fn, fn).catch((e) => console.warn('beta:', e && e.message)));

const lerLocal = async (chaves) => api.storage.local.get(chaves);
const lerSessao = async (k) => (api.storage.session ? (await api.storage.session.get(k))[k] : undefined);
const gravarSessao = async (k, v) => api.storage.session && api.storage.session.set({ [k]: v });

async function carregarConfig() {
  let managed = {};
  try { managed = await api.storage.managed.get(null); } catch { /* sem politica */ }
  const { cfg_agente } = await lerLocal('cfg_agente');
  return mesclarConfig(managed, cfg_agente);
}

function enviarNativo(msg) {
  return new Promise((resolve, reject) => {
    api.runtime.sendNativeMessage(HOST_NATIVO, msg, (resp) => {
      const e = api.runtime.lastError;
      if (e) reject(new Error(e.message));
      else resolve(resp);
    });
  });
}

async function marcarEstado(parcial) {
  const { estado = {} } = await lerLocal('estado');
  await api.storage.local.set({ estado: { ...estado, ...parcial } });
}

async function atualizarConfigDoAgente(forcar = false) {
  const { cfg_agente_ts = 0 } = await lerLocal('cfg_agente_ts');
  if (!forcar && Date.now() - cfg_agente_ts < CONFIG_VALIDADE_MS) return;
  try {
    const r = await enviarNativo({ v: 1, op: 'config' });
    if (r && r.v === 1) {
      await api.storage.local.set({ cfg_agente: { catalogo_aprovado: r.catalogo_aprovado, coleta: r.coleta }, cfg_agente_ts: Date.now() });
      await marcarEstado({ host: 'ok' });
    }
  } catch (e) {
    await api.storage.local.set({ cfg_agente_ts: Date.now() }); // nao insistir a cada evento
    await marcarEstado({ host: 'ausente', erro: String(e.message).slice(0, 120) });
  }
}

async function registrar(tipo, dominio, metodo) {
  if (!dominio) return;
  const cfg = await carregarConfig();
  if (!cfg.coleta) return;
  const { agregado = {} } = await lerLocal('agregado');
  const ag = new Agregador(agregado);
  ag.registrar(tipo, dominio, Date.now(), metodo);
  await api.storage.local.set({ agregado: ag.exportar() });
}

async function registrarLogin(dominio, metodo) {
  if (!dominio) return;
  const dedup = (await lerSessao('dedup')) || {};
  const chave = `${dominio}|${metodo}`;
  const agora = Date.now();
  if (dedup[chave] && agora - dedup[chave] < DEDUP_LOGIN_MS) return;
  for (const k of Object.keys(dedup)) if (agora - dedup[k] > DEDUP_LOGIN_MS) delete dedup[k];
  dedup[chave] = agora;
  await gravarSessao('dedup', dedup);
  await registrar('saas.login', dominio, metodo);
}

// Fecha janelas encerradas, poe na fila e tenta enviar.
async function ciclo(agora = Date.now()) {
  await atualizarConfigDoAgente();
  const cfg = await carregarConfig();
  const { agregado = {}, fila = [] } = await lerLocal(['agregado', 'fila']);
  const ag = new Agregador(agregado);
  const fechados = ag.fechar(agora);
  let nova = fila;
  if (cfg.coleta) nova = enfileirar(fila, prepararEventos(fechados, cfg.catalogo));
  await api.storage.local.set({ agregado: ag.exportar(), fila: cfg.coleta ? nova : [] });
  if (!cfg.coleta) return;
  await enviarFila();
}

async function enviarFila() {
  const { fila = [] } = await lerLocal('fila');
  let restante = fila;
  for (const lote of lotes(fila)) {
    try {
      const r = await enviarNativo({ v: 1, op: 'eventos', eventos: lote });
      if (!r || r.ok === false) throw new Error('host nao confirmou');
      restante = restante.slice(lote.length);
      await api.storage.local.set({ fila: restante });
      await marcarEstado({ host: 'ok', ultimoEnvio: new Date().toISOString(), erro: '' });
    } catch (e) {
      await marcarEstado({ host: 'ausente', erro: String(e.message).slice(0, 120) });
      return; // mantem a fila e tenta de novo no proximo ciclo
    }
  }
}

// --- Captura -----------------------------------------------------------------------------
// webRequest (so observacao, sem bloquear) enxerga cada salto de redirecionamento da navegacao
// de topo; webNavigation.onCommitted conta o destino final. Nenhuma URL e guardada.
api.webRequest.onBeforeRequest.addListener((d) => {
  if (d.type !== 'main_frame' || d.tabId < 0) return;
  serial(async () => {
    const cls = classificarLogin(d.url);
    const dom = dominioDaUrl(d.url);
    const origens = (await lerSessao('origens')) || {};
    if (cls) {
      const app = cls.destino || origens[d.tabId] || dom;
      await registrarLogin(app, cls.metodo);
    } else if (dom) {
      origens[d.tabId] = dom;
      await gravarSessao('origens', origens);
      // Sem sinal de autenticacao: so saas.uso (registrado em onCommitted), nunca saas.login (spec R5).
    }
  });
}, { urls: ['http://*/*', 'https://*/*'], types: ['main_frame'] });

api.webNavigation.onCommitted.addListener((d) => {
  if (d.frameId !== 0) return;
  serial(async () => {
    const dom = dominioDaUrl(d.url);
    if (!dom) return;
    await registrar('saas.uso', dom);
  });
});

api.webNavigation.onCompleted.addListener((d) => {
  if (d.frameId !== 0) return;
  serial(async () => {
    const dom = dominioDaUrl(d.url);
    if (!dom) return;
    await atualizarConfigDoAgente();
    const cfg = await carregarConfig();
    if (!cfg.coleta || !cfg.aviso || !cfg.catalogo || aprovado(dom, cfg.catalogo)) return;
    const avisados = (await lerSessao('avisados')) || {};
    if (avisados[dom]) return;
    avisados[dom] = true;
    await gravarSessao('avisados', avisados);
    api.tabs.sendMessage(d.tabId, { t: 'aviso', dominio: dom }).catch(() => {});
  });
});

api.runtime.onMessage.addListener((msg, sender) => {
  // So aceita do content script da propria extensao, em aba, e so o fato "senha" ou "login-desconhecido".
  if (sender.id !== api.runtime.id || !sender.tab || !msg) return;
  const metodo = msg.t === 'senha' ? 'senha' : msg.t === 'login-desconhecido' ? 'desconhecido' : null;
  if (!metodo) return;
  const dom = dominioDaUrl(sender.tab.url || '');
  serial(() => registrarLogin(dom, metodo));
});

api.tabs.onRemoved.addListener((tabId) => serial(async () => {
  const origens = (await lerSessao('origens')) || {};
  delete origens[tabId];
  await gravarSessao('origens', origens);
}));

function agendar() {
  api.alarms.get(ALARME).then((a) => { if (!a) api.alarms.create(ALARME, { periodInMinutes: 1 }); });
}
api.alarms.onAlarm.addListener((a) => { if (a.name === ALARME) serial(() => ciclo()); });
api.runtime.onInstalled.addListener(() => { agendar(); serial(() => atualizarConfigDoAgente(true)); });
api.runtime.onStartup.addListener(() => { agendar(); serial(() => atualizarConfigDoAgente(true)); });
agendar();
serial(() => atualizarConfigDoAgente());

// Gancho de diagnostico e testes (so acessivel pelo DevTools/CDP, nao por paginas nem mensagens).
self.__beta = { ciclo: (agora) => serial(() => ciclo(agora)), config: (f) => serial(() => atualizarConfigDoAgente(f)) };
