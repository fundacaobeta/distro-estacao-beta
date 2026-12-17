// Pagina de transparencia: mostra a situacao e o que esta guardado, sem inventar nada.
import { Agregador } from '../src/agregador.js';
import { contatoEncarregado, mesclarConfig } from '../src/nucleo.js';

const sim = (b) => (b ? 'sim' : 'não');
const linha = (dl, k, v) => {
  const dt = document.createElement('dt'); dt.textContent = k;
  const dd = document.createElement('dd'); dd.textContent = v;
  dl.append(dt, dd);
};

async function main() {
  let managed = {};
  try { managed = await chrome.storage.managed.get(null); } catch { /* sem politica */ }
  const { cfg_agente, estado = {}, fila = [], agregado = {} } = await chrome.storage.local.get(['cfg_agente', 'estado', 'fila', 'agregado']);
  const cfg = mesclarConfig(managed, cfg_agente);

  const dl = document.getElementById('situacao');
  dl.replaceChildren();
  linha(dl, 'Coleta ativa', sim(cfg.coleta));
  linha(dl, 'Lista de aprovados', cfg.catalogo ? `${cfg.catalogo.length} domínio(s)` : 'não recebida');
  linha(dl, 'Aviso em não aprovado', sim(cfg.aviso));
  linha(dl, 'BETA Agente', estado.host === 'ok' ? 'conectado' : 'não encontrado (os dados ficam guardados aqui)');
  linha(dl, 'Último envio', estado.ultimoEnvio || 'nenhum');

  const dpo = document.getElementById('encarregado');
  dpo.replaceChildren();
  const contato = contatoEncarregado(managed);
  if (contato.length) contato.forEach((c) => linha(dpo, c.rotulo, c.valor));
  else linha(dpo, 'Contato', 'contato não configurado pela TI');

  const ul = document.getElementById('pendentes');
  const itens = [
    ...fila.map((e) => ({ tipo: e.tipo, ...e.dados })),
    ...new Agregador(agregado).pendentes(),
  ];
  if (!itens.length) {
    const li = document.createElement('li'); li.textContent = 'Nada guardado no momento.'; ul.append(li);
  }
  for (const i of itens.slice(-50)) {
    const li = document.createElement('li');
    const tipo = i.tipo === 'saas.login' ? `login (${i.metodo || 'desconhecido'})` : 'uso';
    li.textContent = `${i.dominio}: ${tipo}, ${i.contagem}x`;
    ul.append(li);
  }
}
main();
