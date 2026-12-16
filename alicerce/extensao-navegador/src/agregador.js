// Agregacao por janela de 15 minutos. Guarda so contadores por (janela, tipo, dominio, metodo).
export const JANELA_MS = 15 * 60 * 1000;

export class Agregador {
  /** @param {Object<string,number>} [estado] mapa serializado (para sobreviver ao service worker) */
  constructor(estado = {}) {
    this.mapa = new Map(Object.entries(estado));
  }

  registrar(tipo, dominio, ts, metodo = '') {
    const inicio = Math.floor(ts / JANELA_MS) * JANELA_MS;
    const chave = [inicio, tipo, dominio, metodo].join('|');
    this.mapa.set(chave, (this.mapa.get(chave) || 0) + 1);
  }

  /** Remove e devolve os eventos das janelas ja encerradas em `agora`. */
  fechar(agora) {
    const eventos = [];
    for (const [chave, contagem] of [...this.mapa]) {
      const [inicioTxt, tipo, dominio, metodo] = chave.split('|');
      const inicio = Number(inicioTxt);
      const fim = inicio + JANELA_MS;
      if (fim > agora) continue;
      this.mapa.delete(chave);
      const dados = {
        dominio,
        contagem,
        janela_inicio: new Date(inicio).toISOString(),
        janela_fim: new Date(fim).toISOString(),
      };
      if (tipo === 'saas.login') dados.metodo = metodo || 'desconhecido';
      eventos.push({ tipo, dados });
    }
    eventos.sort((a, b) => a.dados.janela_inicio.localeCompare(b.dados.janela_inicio) || a.dados.dominio.localeCompare(b.dados.dominio));
    return eventos;
  }

  exportar() {
    return Object.fromEntries(this.mapa);
  }

  /** Visao para a pagina de transparencia: o que esta acumulado e ainda nao fechou. */
  pendentes() {
    return [...this.mapa].map(([chave, contagem]) => {
      const [, tipo, dominio, metodo] = chave.split('|');
      return { tipo, dominio, metodo, contagem };
    });
  }
}
