use crate::config::Config;
use coletores::{Acumulador, Amostrador};
use contrato::dados::AgenteEstado;
use contrato::{Evento, Origem};
use envio::{Backoff, Cliente, ConfigCliente, ErroEnvio};
use serde::Serialize;
use std::collections::hash_map::DefaultHasher;
use std::collections::{HashSet, VecDeque};
use std::fs;
use std::hash::{Hash, Hasher};
use std::io;
use std::sync::mpsc::{Receiver, RecvTimeoutError};
use std::time::{Duration, Instant};

/// Maximo de bytes por POST (antes de gzip).
const LOTE_BYTES: u64 = 1024 * 1024;
const MAX_ARQ_ENTRADA: u64 = 64 * 1024;
const MAX_ENTRADA_POR_CICLO: usize = 2000;

/// Id estavel do dispositivo: o da config, ou um UUID v4 gerado uma vez e guardado em `dir_dados`.
pub fn id_dispositivo(c: &Config) -> io::Result<String> {
    if let Some(d) = c.dispositivo.as_ref().filter(|d| !d.trim().is_empty()) {
        return Ok(d.clone());
    }
    let p = c.dir_dados.join("dispositivo-id");
    if let Ok(t) = fs::read_to_string(&p) {
        let t = t.trim();
        if !t.is_empty() {
            return Ok(t.to_string());
        }
    }
    fs::create_dir_all(&c.dir_dados)?;
    let id = uuid::Uuid::new_v4().to_string();
    fs::write(&p, &id)?;
    Ok(id)
}

fn hash_de(v: &impl Serialize) -> u64 {
    let mut h = DefaultHasher::new();
    serde_json::to_string(v).unwrap_or_default().hash(&mut h);
    h.finish()
}

/// Chave de deduplicacao dos eventos da extensao, que reenvia quando perde a resposta:
/// `saas.uso` = dominio + janela_inicio; `saas.login` = dominio + janela_inicio + metodo.
pub fn chave_dedup(ev: &Evento) -> Option<String> {
    let g = |k: &str| ev.dados.get(k).and_then(|v| v.as_str()).unwrap_or("");
    match ev.tipo.as_str() {
        "saas.uso" => Some(format!("uso|{}|{}", g("dominio"), g("janela_inicio"))),
        "saas.login" => Some(format!("login|{}|{}|{}", g("dominio"), g("janela_inicio"), g("metodo"))),
        _ => None,
    }
}

/// Chaves vistas recentemente (as ultimas `CAP`), guardadas em `dir_dados/dedup.txt` para sobreviver a reinicios.
struct Dedup {
    arq: std::path::PathBuf,
    ordem: VecDeque<String>,
    set: HashSet<String>,
}

impl Dedup {
    const CAP: usize = 10_000;

    fn abrir(arq: std::path::PathBuf) -> Dedup {
        let mut d = Dedup { arq, ordem: VecDeque::new(), set: HashSet::new() };
        if let Ok(t) = fs::read_to_string(&d.arq) {
            for l in t.lines().filter(|l| !l.is_empty()) {
                d.inserir(l.to_string());
            }
        }
        d
    }

    fn inserir(&mut self, k: String) -> bool {
        if !self.set.insert(k.clone()) {
            return false;
        }
        self.ordem.push_back(k);
        while self.ordem.len() > Self::CAP {
            if let Some(v) = self.ordem.pop_front() {
                self.set.remove(&v);
            }
        }
        true
    }

    /// `true` se a chave e nova (e a registra).
    fn nova(&mut self, k: String) -> bool {
        self.inserir(k)
    }

    fn salvar(&self) {
        let t: Vec<&str> = self.ordem.iter().map(String::as_str).collect();
        let _ = fs::write(&self.arq, t.join("\n"));
    }
}

#[derive(Debug, Default, Serialize)]
pub struct Resumo {
    pub eventos_gerados: u64,
    pub eventos_enviados: u64,
    pub fila_eventos: u64,
    pub envio_ok: bool,
    pub erro: Option<String>,
}

pub struct Agente {
    cfg: Config,
    dispositivo: String,
    fila: fila::Fila,
    cliente: Cliente,
    backoff: Backoff,
    amostrador: Amostrador,
    janela: Acumulador,
    janela_inicio: String,
    hash_hw: Option<u64>,
    hash_sw: Option<u64>,
    hash_pol: Option<u64>,
    dedup: Dedup,
    inicio: Instant,
    erros_envio: u64,
    gerados: u64,
    enviados: u64,
}

impl Agente {
    pub fn novo(cfg: Config) -> Result<Agente, String> {
        let dispositivo = id_dispositivo(&cfg).map_err(|e| format!("id do dispositivo: {e}"))?;
        let fila = fila::Fila::abrir(fila::Config {
            dir: cfg.dir_fila(),
            limite_bytes: cfg.fila.limite_mb * 1024 * 1024,
            max_segmento_bytes: cfg.fila.segmento_kb * 1024,
        })
        .map_err(|e| format!("fila: {e}"))?;
        let cliente = Cliente::novo(&ConfigCliente {
            endpoint: cfg.envio.endpoint.clone(),
            ca: cfg.envio.ca.clone(),
            cert_cliente: cfg.envio.cert_cliente.clone(),
            chave_cliente: cfg.envio.chave_cliente.clone(),
            timeout: Duration::from_secs(cfg.envio.timeout_s),
        })?;
        let backoff = Backoff::novo(Duration::from_secs(cfg.envio.backoff_min_s), Duration::from_secs(cfg.envio.backoff_max_s));
        let dedup_arq = cfg.dir_dados.join("dedup.txt");
        Ok(Agente {
            cfg,
            dispositivo,
            fila,
            cliente,
            backoff,
            amostrador: Amostrador::novo(),
            janela: Acumulador::default(),
            janela_inicio: contrato::agora_rfc3339(),
            hash_hw: None,
            hash_sw: None,
            hash_pol: None,
            dedup: Dedup::abrir(dedup_arq),
            inicio: Instant::now(),
            erros_envio: 0,
            gerados: 0,
            enviados: 0,
        })
    }

    fn empilhar(&mut self, ev: &Evento) {
        if let Err(e) = ev.validar() {
            eprintln!("evento {} descartado, fora do contrato: {e}", ev.tipo);
            return;
        }
        match self.fila.empilhar(&ev.tipo, &ev.para_linha()) {
            Ok(()) => self.gerados += 1,
            Err(e) => eprintln!("fila: {e}"),
        }
    }

    fn emitir(&mut self, tipo: &str, dados: &impl Serialize) {
        let v = serde_json::to_value(dados).expect("dados serializam");
        let ev = Evento::novo(&self.cfg.tenant, &self.dispositivo, Origem::Agente, tipo, v);
        self.empilhar(&ev);
    }

    /// Emite hardware e software se mudaram desde a ultima vez (ou na primeira vez).
    pub fn inventarios(&mut self) {
        let hw = coletores::hardware();
        let h = hash_de(&hw);
        if self.hash_hw != Some(h) {
            self.hash_hw = Some(h);
            self.emitir("inventario.hardware", &hw);
        }
        let inv = coletores::inventario_do_sistema();
        match inv.coletar() {
            Ok(itens) => {
                let sw = contrato::dados::Software { itens };
                let h = hash_de(&sw);
                if self.hash_sw != Some(h) {
                    self.hash_sw = Some(h);
                    self.emitir("inventario.software", &sw);
                }
            }
            Err(e) => eprintln!("inventario de software ({}): {e}", inv.nome()),
        }
    }

    /// Emite `conformidade.politica` na primeira vez e quando o estado muda.
    pub fn conformidade(&mut self) {
        let pol = coletores::politica_da_estacao(&self.cfg.raiz_estacao);
        let h = hash_de(&pol);
        if self.hash_pol != Some(h) {
            self.hash_pol = Some(h);
            self.emitir("conformidade.politica", &pol);
        }
    }

    pub fn amostrar(&mut self) {
        let a = self.amostrador.amostrar();
        self.janela.somar(a);
    }

    pub fn fechar_janela(&mut self) {
        let fim = contrato::agora_rfc3339();
        if let Some(s) = self.janela.fechar(&self.janela_inicio, &fim) {
            self.emitir("saude.recursos", &s);
        }
        self.janela_inicio = fim;
    }

    pub fn emitir_estado(&mut self) {
        let e = self.fila.estatisticas();
        let estado = AgenteEstado {
            versao: crate::VERSAO.into(),
            fila_eventos: e.eventos,
            fila_bytes: e.bytes,
            erros_envio: self.erros_envio,
            descartados: e.descartados,
            uptime_s: self.inicio.elapsed().as_secs(),
        };
        self.emitir("agente.estado", &estado);
    }

    /// Recolhe os eventos que o host de mensagens nativas deixou no spool.
    pub fn ingerir_entrada(&mut self) {
        let Ok(rd) = fs::read_dir(self.cfg.dir_entrada()) else { return };
        let mut novos = false;
        for e in rd.flatten().take(MAX_ENTRADA_POR_CICLO) {
            let p = e.path();
            if p.extension().and_then(|x| x.to_str()) != Some("ndj") {
                continue;
            }
            let ok = e.metadata().map(|m| m.len() <= MAX_ARQ_ENTRADA).unwrap_or(false)
                && fs::read_to_string(&p).ok().and_then(|t| Evento::de_linha(t.trim()).ok()).is_some_and(|ev| {
                    // o spool aceita so eventos da extensao para este tenant e dispositivo
                    let valido = ev.origem == Origem::Extensao
                        && ev.tenant == self.cfg.tenant
                        && ev.dispositivo == self.dispositivo;
                    if valido {
                        // reenvio da extensao (resposta perdida): mesma chave, nao vai duas vezes
                        let nova = chave_dedup(&ev).is_none_or(|k| self.dedup.nova(k));
                        if nova {
                            self.empilhar(&ev);
                            novos = true;
                        }
                    }
                    valido
                });
            if !ok {
                eprintln!("spool: arquivo recusado {}", p.display());
            }
            let _ = fs::remove_file(&p);
        }
        if novos {
            self.dedup.salvar();
        }
    }

    /// Envia a fila (segmentos selados) em lotes. Para no primeiro erro temporario.
    pub fn enviar(&mut self) -> Result<u64, String> {
        self.fila.selar();
        let mut total = 0u64;
        loop {
            let lote = match self.fila.proximo_lote(LOTE_BYTES) {
                Ok(Some(l)) => l,
                Ok(None) => return Ok(total),
                Err(e) => return Err(format!("fila: {e}")),
            };
            let n = lote.linhas.len() as u64;
            match self.cliente.enviar(&lote.linhas) {
                Ok(()) => {
                    self.fila.confirmar(lote).map_err(|e| format!("fila: {e}"))?;
                    self.enviados += n;
                    total += n;
                }
                Err(ErroEnvio::Permanente(c, m)) => {
                    // lote que o servidor recusa para sempre: descarta para nao travar a fila
                    eprintln!("lote recusado (HTTP {c}): {m}");
                    self.erros_envio += 1;
                    self.fila.descartar(lote).map_err(|e| format!("fila: {e}"))?;
                }
                Err(e @ ErroEnvio::Temporario(_)) => {
                    self.erros_envio += 1;
                    return Err(e.to_string());
                }
            }
        }
    }

    /// Um ciclo completo, para teste e diagnostico (`--uma-vez`).
    pub fn uma_vez(&mut self) -> Resumo {
        self.amostrador.aquecer();
        self.amostrar();
        self.fechar_janela();
        self.inventarios();
        self.conformidade();
        self.emitir_estado();
        self.ingerir_entrada();
        let r = self.enviar();
        Resumo {
            eventos_gerados: self.gerados,
            eventos_enviados: self.enviados,
            fila_eventos: self.fila.estatisticas().eventos,
            envio_ok: r.is_ok(),
            erro: r.err(),
        }
    }

    /// Laco do daemon. Termina quando `parar` recebe um valor ou e fechado.
    pub fn executar(&mut self, parar: Receiver<()>) {
        let i = self.cfg.intervalos.clone();
        let s = Duration::from_secs;
        let agora = Instant::now();
        self.inventarios();
        self.conformidade();
        self.emitir_estado();
        let (mut t_amostra, mut t_janela, mut t_envio, mut t_inv, mut t_estado) =
            (agora + s(i.amostra_s), agora + s(i.janela_saude_s), agora, agora + s(i.inventario_s), agora + s(i.estado_s));
        loop {
            let proximo = [t_amostra, t_janela, t_envio, t_inv, t_estado].into_iter().min().expect("5 prazos");
            match parar.recv_timeout(proximo.saturating_duration_since(Instant::now())) {
                Err(RecvTimeoutError::Timeout) => {}
                _ => return,
            }
            let agora = Instant::now();
            if agora >= t_amostra {
                self.amostrar();
                t_amostra = agora + s(i.amostra_s);
            }
            if agora >= t_janela {
                self.fechar_janela();
                t_janela = agora + s(i.janela_saude_s);
            }
            if agora >= t_inv {
                self.inventarios();
                self.conformidade();
                t_inv = agora + s(i.inventario_s);
            }
            if agora >= t_estado {
                self.emitir_estado();
                t_estado = agora + s(i.estado_s);
            }
            if agora >= t_envio {
                self.ingerir_entrada();
                t_envio = match self.enviar() {
                    Ok(_) => {
                        self.backoff.zerar();
                        agora + s(i.envio_s)
                    }
                    Err(e) => {
                        let espera = self.backoff.proximo();
                        eprintln!("envio: {e}; nova tentativa em {}s", espera.as_secs());
                        agora + espera
                    }
                };
            }
        }
    }
}
