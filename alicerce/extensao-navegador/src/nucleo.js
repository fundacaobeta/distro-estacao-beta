// Funcoes puras: catalogo, configuracao, fila e guarda de privacidade.
export const HOST_NATIVO = 'br.beta.agente';
export const MAX_EVENTOS_POR_MENSAGEM = 256;
export const MAX_FILA = 2000;
export const METODOS = ['senha', 'oauth', 'sso', 'desconhecido'];

const RE_DOMINIO = /^(?=.{1,253}$)([a-z0-9-]{1,63}\.)+[a-z0-9-]{1,63}$/;

/** Dominio aprovado se for igual a uma entrada do catalogo ou subdominio dela. */
export function aprovado(dominio, catalogo) {
  return catalogo.some((c) => dominio === c || dominio.endsWith('.' + c));
}

function normalizarCatalogo(lista) {
  if (!Array.isArray(lista)) return null;
  return [...new Set(lista.filter((d) => typeof d === 'string').map((d) => d.trim().toLowerCase()).filter((d) => RE_DOMINIO.test(d)))];
}

/**
 * Junta a politica gerenciada (storage.managed) com a configuracao recebida do agente.
 * - catalogo: a politica prevalece quando define CatalogoAprovado; senao vale o do agente; senao null (desconhecido).
 * - coleta: so fica ligada se ninguem a desligou (politica ColetaSaas=false ou agente coleta.saas=false).
 * - aviso: so por politica (AvisoNaoAprovado), padrao desligado.
 */
export function mesclarConfig(managed, agente) {
  const m = managed && typeof managed === 'object' ? managed : {};
  const a = agente && typeof agente === 'object' ? agente : {};
  const catM = normalizarCatalogo(m.CatalogoAprovado);
  const catA = normalizarCatalogo(a.catalogo_aprovado);
  const catalogo = catM && catM.length ? catM : catA;
  const coleta = m.ColetaSaas !== false && !(a.coleta && a.coleta.saas === false);
  return { catalogo: catalogo && catalogo.length ? catalogo : null, coleta, aviso: m.AvisoNaoAprovado === true };
}

/** Acrescenta `aprovado` (so quando ha catalogo) e descarta o que nao passa na guarda. */
export function prepararEventos(eventos, catalogo) {
  const saida = [];
  for (const ev of eventos) {
    const e = { tipo: ev.tipo, dados: { ...ev.dados } };
    if (catalogo) e.dados.aprovado = aprovado(e.dados.dominio, catalogo);
    if (eventoSeguro(e)) saida.push(e);
  }
  return saida;
}

const CHAVES_DADOS = new Set(['dominio', 'contagem', 'janela_inicio', 'janela_fim', 'metodo', 'aprovado']);
const RE_DATA = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$/;

/** Guarda de privacidade: so passa o que o contrato permite, com forma estrita. */
export function eventoSeguro(ev) {
  if (!ev || typeof ev !== 'object') return false;
  if (Object.keys(ev).sort().join() !== 'dados,tipo') return false;
  if (ev.tipo !== 'saas.uso' && ev.tipo !== 'saas.login') return false;
  const d = ev.dados;
  if (!d || typeof d !== 'object') return false;
  for (const k of Object.keys(d)) if (!CHAVES_DADOS.has(k)) return false;
  if (typeof d.dominio !== 'string' || !RE_DOMINIO.test(d.dominio)) return false;
  if (!Number.isInteger(d.contagem) || d.contagem < 1) return false;
  if (!RE_DATA.test(d.janela_inicio) || !RE_DATA.test(d.janela_fim)) return false;
  if (ev.tipo === 'saas.login' && !METODOS.includes(d.metodo)) return false;
  if (ev.tipo === 'saas.uso' && 'metodo' in d) return false;
  if ('aprovado' in d && typeof d.aprovado !== 'boolean') return false;
  return true;
}

/** Anexa eventos a fila e descarta os mais antigos acima do limite. */
export function enfileirar(fila, novos, max = MAX_FILA) {
  const f = fila.concat(novos);
  return f.length > max ? f.slice(f.length - max) : f;
}

export function lotes(eventos, tamanho = MAX_EVENTOS_POR_MENSAGEM) {
  const r = [];
  for (let i = 0; i < eventos.length; i += tamanho) r.push(eventos.slice(i, i + tamanho));
  return r;
}
