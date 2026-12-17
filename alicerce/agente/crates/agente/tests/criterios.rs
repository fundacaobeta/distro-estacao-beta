//! Criterios de aceite de gestao/agente-beta que dao para provar sem Docker e sem rede externa.
//! Usa os binarios reais (`beta-agente`, `beta-agente-host`) e o receptor de teste em 127.0.0.1.
mod pki;
use contrato::{Evento, Origem};
use envio::{receptor, tls, Cliente, ConfigCliente, ErroEnvio};
use serde_json::{json, Value};
use std::io::{BufRead, BufReader, Write};
use std::net::TcpListener;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{atomic::{AtomicBool, Ordering}, Arc};
use std::time::Duration;

struct Servidor {
    addr: String,
    saida: PathBuf,
    parar: Arc<AtomicBool>,
}
impl Drop for Servidor {
    fn drop(&mut self) {
        self.parar.store(true, Ordering::Relaxed);
    }
}

fn subir(d: &Path, tls: Option<Arc<envio::rustls::ServerConfig>>) -> Servidor {
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap().to_string();
    let saida = d.join("recebido.ndjson");
    let parar = Arc::new(AtomicBool::new(false));
    let (c, p) = (receptor::Config { saida: saida.clone(), tls }, parar.clone());
    std::thread::spawn(move || receptor::servir(l, c, p).unwrap());
    Servidor { addr, saida, parar }
}

fn config(d: &Path, endpoint: &str) -> PathBuf {
    let p = d.join("agente.toml");
    let t = format!(
        "tenant = 'betim-teste'\ndispositivo = 'd-teste-1'\ndir_dados = '{}'\n[envio]\nendpoint = '{endpoint}'\ntimeout_s = 5\n",
        d.join("dados").display()
    );
    std::fs::write(&p, t).unwrap();
    p
}

fn rodar(cfg: &Path) -> (bool, Value) {
    let o = Command::new(env!("CARGO_BIN_EXE_beta-agente")).arg("--config").arg(cfg).arg("--uma-vez").output().unwrap();
    let saida = String::from_utf8_lossy(&o.stdout).to_string();
    let json = saida.lines().rev().find_map(|l| serde_json::from_str::<Value>(l).ok()).unwrap_or(Value::Null);
    (o.status.success(), json)
}

fn eventos(saida: &Path) -> Vec<Evento> {
    std::fs::read_to_string(saida).unwrap_or_default().lines().map(|l| Evento::de_linha(l).expect("evento valido")).collect()
}

fn strings(v: &Value, acc: &mut Vec<String>) {
    match v {
        Value::String(s) => acc.push(s.clone()),
        Value::Array(a) => a.iter().for_each(|x| strings(x, acc)),
        Value::Object(m) => m.values().for_each(|x| strings(x, acc)),
        _ => {}
    }
}

// CA2 gestao/agente-beta (parcial)
// Parcial por dois motivos. (1) Roda so no sistema desta maquina; a spec pede Linux, Windows e macOS.
// (2) O agente emite 4 dos 5 tipos de R2: `conformidade.politica` existe no contrato mas nenhum
// coletor o emite (achado, veja `achado_agente_nao_emite_conformidade_politica`). O teste prova os
// tipos emitidos e que nenhum evento traz hostname, serial ou usuario.
#[test]
fn coleta_completa_emite_os_tipos_do_agente_sem_hostname_serial_ou_usuario() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let (ok, resumo) = rodar(&config(d.path(), &format!("http://{}", s.addr)));
    assert!(ok, "{resumo}");
    let evs = eventos(&s.saida);
    let tipos: std::collections::BTreeSet<&str> = evs.iter().map(|e| e.tipo.as_str()).collect();
    for esperado in ["inventario.hardware", "inventario.software", "saude.recursos", "agente.estado"] {
        assert!(tipos.contains(esperado), "faltou {esperado}; veio {tipos:?}");
    }
    assert!(evs.iter().all(|e| e.origem == Origem::Agente));

    let host = String::from_utf8_lossy(&Command::new("hostname").output().unwrap().stdout).trim().to_lowercase();
    let curto = host.split('.').next().unwrap_or("").to_string();
    let usuario = std::env::var("USER").or_else(|_| std::env::var("USERNAME")).unwrap_or_default().to_lowercase();
    let mut valores = Vec::new();
    for e in &evs {
        strings(&e.dados, &mut valores);
        valores.push(e.dispositivo.clone());
    }
    for v in valores.iter().map(|v| v.to_lowercase()) {
        for proibido in [&host, &curto, &usuario] {
            assert!(proibido.is_empty() || v != *proibido, "valor igual a hostname ou usuario: {v}");
        }
    }
    let bruto = std::fs::read_to_string(&s.saida).unwrap();
    for campo in ["\"hostname\"", "\"serial\"", "\"usuario\"", "\"user\"", "\"username\""] {
        assert!(!bruto.contains(campo), "campo {campo} no evento");
    }
}

// Achado de CA2: R2 lista `conformidade.politica` entre os tipos do agente. O teste abaixo afirma o
// que a spec pede e fica ignorado enquanto o produto nao atende. Rode com `cargo test -- --ignored`.
#[test]
#[ignore = "ACHADO: o agente nao emite conformidade.politica (so existe no contrato)"]
fn achado_agente_nao_emite_conformidade_politica() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let (ok, resumo) = rodar(&config(d.path(), &format!("http://{}", s.addr)));
    assert!(ok, "{resumo}");
    assert!(eventos(&s.saida).iter().any(|e| e.tipo == "conformidade.politica"));
}

// ---------------------------------------------------------------- CA3
fn host_conversar(cfg: &Path, mensagens: &[String]) -> Vec<Value> {
    let mut host = Command::new(env!("CARGO_BIN_EXE_beta-agente-host"))
        .env("BETA_AGENTE_CONFIG", cfg)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    {
        let mut si = host.stdin.take().unwrap();
        for m in mensagens {
            si.write_all(&(m.len() as u32).to_ne_bytes()).unwrap();
            si.write_all(m.as_bytes()).unwrap();
        }
    }
    let o = host.wait_with_output().unwrap();
    let mut b = &o.stdout[..];
    let mut r = Vec::new();
    while b.len() >= 4 {
        let n = u32::from_ne_bytes(b[..4].try_into().unwrap()) as usize;
        r.push(serde_json::from_slice(&b[4..4 + n]).unwrap());
        b = &b[4 + n..];
    }
    r
}

// CA3 gestao/agente-beta
// O "host falso" e o proprio beta-agente-host, conduzido por quem fala o protocolo do navegador
// (prefixo de 4 bytes na entrada padrao).
#[test]
fn host_troca_config_e_eventos_e_rejeita_257_eventos() {
    let d = tempfile::tempdir().unwrap();
    let cfg = d.path().join("agente.toml");
    std::fs::write(&cfg, format!(
        "tenant='betim-teste'\ndispositivo='d-teste-1'\ndir_dados='{}'\n[envio]\nendpoint='http://127.0.0.1:1'\n[extensao]\ncatalogo_aprovado=['exemplo.com.br']\n",
        d.path().join("dados").display())).unwrap();
    let ev = json!({"tipo":"saas.uso","dados":{"dominio":"exemplo.com.br","contagem":1,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"}});
    let lote = |n: usize| json!({"v":1,"op":"eventos","eventos":vec![ev.clone(); n]}).to_string();
    let r = host_conversar(&cfg, &[json!({"v":1,"op":"config"}).to_string(), lote(256), lote(257)]);
    assert_eq!(r[0], json!({"v":1,"catalogo_aprovado":["exemplo.com.br"],"coleta":{"saas":true}}));
    assert_eq!(r[1], json!({"v":1,"ok":true}));
    assert_eq!(r[2]["v"], 1);
    assert!(r[2]["erro"].as_str().unwrap().contains("256"), "{}", r[2]);
    assert!(r[2].get("ok").is_none(), "257 eventos nao pode ser aceito: {}", r[2]);
    let spool = std::fs::read_dir(d.path().join("dados/entrada")).unwrap().count();
    assert_eq!(spool, 256, "so a mensagem de 256 deixa eventos no spool");
}

// ---------------------------------------------------------------- CA4
mod certificados {
    use rcgen::{date_time_ymd, BasicConstraints, CertificateParams, DnType, ExtendedKeyUsagePurpose, IsCa, KeyPair, SanType};
    use std::net::{IpAddr, Ipv4Addr};
    use std::path::{Path, PathBuf};

    pub struct Jogo {
        pub ca: PathBuf,
        pub servidor_cert: PathBuf,
        pub servidor_chave: PathBuf,
        pub valido: (PathBuf, PathBuf),
        pub expirado: (PathBuf, PathBuf),
        pub outro_tenant: (PathBuf, PathBuf),
    }

    fn ca(nome: &str) -> (rcgen::Certificate, KeyPair) {
        let k = KeyPair::generate().unwrap();
        let mut p = CertificateParams::new(vec![]).unwrap();
        p.is_ca = IsCa::Ca(BasicConstraints::Unconstrained);
        p.distinguished_name.push(DnType::CommonName, nome);
        (p.self_signed(&k).unwrap(), k)
    }

    fn folha(ca: &(rcgen::Certificate, KeyPair), cn: &str, eku: ExtendedKeyUsagePurpose, vencido: bool) -> (String, String) {
        let k = KeyPair::generate().unwrap();
        let mut p = CertificateParams::new(vec!["localhost".to_string()]).unwrap();
        p.subject_alt_names.push(SanType::IpAddress(IpAddr::V4(Ipv4Addr::LOCALHOST)));
        p.distinguished_name.push(DnType::CommonName, cn);
        p.extended_key_usages = vec![eku];
        if vencido {
            p.not_before = date_time_ymd(2020, 1, 1);
            p.not_after = date_time_ymd(2021, 1, 1);
        }
        (p.signed_by(&k, &ca.0, &ca.1).unwrap().pem(), k.serialize_pem())
    }

    fn grava(d: &Path, nome: &str, t: &str) -> PathBuf {
        let p = d.join(nome);
        std::fs::write(&p, t).unwrap();
        p
    }

    pub fn gerar(d: &Path) -> Jogo {
        let a = ca("CA do tenant A");
        let b = ca("CA do tenant B");
        let (sc, sk) = folha(&a, "receptor do tenant A", ExtendedKeyUsagePurpose::ServerAuth, false);
        let par = |nome: &str, c: (String, String)| (grava(d, &format!("{nome}.pem"), &c.0), grava(d, &format!("{nome}.key"), &c.1));
        Jogo {
            ca: grava(d, "ca.pem", &a.0.pem()),
            servidor_cert: grava(d, "servidor.pem", &sc),
            servidor_chave: grava(d, "servidor.key", &sk),
            valido: par("valido", folha(&a, "dispositivo A", ExtendedKeyUsagePurpose::ClientAuth, false)),
            expirado: par("expirado", folha(&a, "dispositivo A vencido", ExtendedKeyUsagePurpose::ClientAuth, true)),
            outro_tenant: par("outro", folha(&b, "dispositivo do tenant B", ExtendedKeyUsagePurpose::ClientAuth, false)),
        }
    }
}

fn evento_estado(n: u64) -> String {
    Evento::novo("betim", "d-1", Origem::Agente, "agente.estado",
        json!({"versao":"0.1.0","fila_eventos":n,"fila_bytes":0,"erros_envio":0,"descartados":0,"uptime_s":1})).para_linha()
}

// CA4 gestao/agente-beta
// O receptor de teste de um tenant confia so na CA daquele tenant: "certificado de outro tenant" e um
// certificado de cliente emitido por outra CA.
#[test]
fn receptor_aceita_certificado_valido_e_recusa_outro_tenant_expirado_e_ausente() {
    let d = tempfile::tempdir().unwrap();
    let j = certificados::gerar(d.path());
    let t = tls::config_servidor(&j.servidor_cert, &j.servidor_chave, Some(&j.ca)).unwrap();
    let s = subir(d.path(), Some(Arc::new(t)));
    let cliente = |par: Option<&(PathBuf, PathBuf)>| {
        Cliente::novo(&ConfigCliente {
            endpoint: format!("https://{}", s.addr),
            ca: Some(j.ca.clone()),
            cert_cliente: par.map(|p| p.0.clone()),
            chave_cliente: par.map(|p| p.1.clone()),
            timeout: Duration::from_secs(5),
        })
        .unwrap()
    };
    for (nome, par) in [("outro tenant", Some(&j.outro_tenant)), ("expirado", Some(&j.expirado)), ("ausente", None)] {
        let r = cliente(par).enviar(&[evento_estado(1)]);
        assert!(matches!(r, Err(ErroEnvio::Temporario(_))), "{nome} deveria ser recusado: {r:?}");
    }
    assert!(std::fs::read_to_string(&s.saida).unwrap().is_empty(), "nada pode ter sido gravado");
    cliente(Some(&j.valido)).enviar(&[evento_estado(2)]).expect("certificado valido e aceito");
    assert_eq!(std::fs::read_to_string(&s.saida).unwrap().lines().count(), 1);
}

// ---------------------------------------------------------------- CA5
fn dados_saude() -> Value {
    json!({"janela_inicio":"2026-12-15T09:55:00Z","janela_fim":"2026-12-15T10:00:00Z","amostras":5,
           "cpu_pct_media":12.5,"cpu_pct_max":40.0,"ram_pct_media":50.0,"ram_pct_max":55.0,"disco_pct_max":61.0})
}

fn evento_do_filho(i: u64) -> (String, String) {
    match i % 3 {
        0 => ("saude.recursos".into(), Evento::novo("betim-teste", "d-filho", Origem::Agente, "saude.recursos", dados_saude()).para_linha()),
        1 => ("agente.estado".into(), Evento::novo("betim-teste", "d-filho", Origem::Agente, "agente.estado",
            json!({"versao":"0.1.0","fila_eventos":i,"fila_bytes":0,"erros_envio":0,"descartados":0,"uptime_s":1})).para_linha()),
        _ => ("saas.uso".into(), Evento::novo("betim-teste", "d-filho", Origem::Extensao, "saas.uso",
            json!({"dominio":format!("s{i}.com.br"),"contagem":1,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"})).para_linha()),
    }
}

/// Processo-filho do teste de kill -9: enfileira 10.000 eventos na fila do agente e espera ser morto.
/// So faz algo quando BETA_FILHO_CFG esta definido; fora disso passa sem efeito.
#[test]
fn filho_enfileirador() {
    let Some(cfg) = std::env::var_os("BETA_FILHO_CFG") else { return };
    let cfg = agente::Config::carregar(Path::new(&cfg)).unwrap();
    let mut f = fila::Fila::abrir(fila::Config {
        dir: cfg.dir_fila(),
        limite_bytes: cfg.fila.limite_mb * 1024 * 1024,
        max_segmento_bytes: cfg.fila.segmento_kb * 1024,
    })
    .unwrap();
    for i in 0..10_000 {
        let (tipo, linha) = evento_do_filho(i);
        f.empilhar(&tipo, &linha).unwrap();
    }
    println!("PRONTO");
    std::io::stdout().flush().unwrap();
    std::thread::sleep(Duration::from_secs(120)); // morre por SIGKILL antes disso
}

// CA5 gestao/agente-beta
#[test]
fn dez_mil_eventos_sobrevivem_a_kill_9_e_chegam_sem_duplicata() {
    let d = tempfile::tempdir().unwrap();
    // receptor fora do ar: porta fechada
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let morta = l.local_addr().unwrap().to_string();
    drop(l);
    let cfg = config(d.path(), &format!("http://{morta}"));

    let mut filho = Command::new(std::env::current_exe().unwrap())
        .args(["--exact", "filho_enfileirador", "--nocapture", "--test-threads=1"])
        .env("BETA_FILHO_CFG", &cfg)
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut rd = BufReader::new(filho.stdout.take().unwrap());
    let mut linha = String::new();
    loop {
        linha.clear();
        assert!(rd.read_line(&mut linha).unwrap() > 0, "o filho terminou antes de enfileirar");
        if linha.contains("PRONTO") {
            break;
        }
    }
    filho.kill().unwrap(); // SIGKILL: sem fechar arquivo, sem selar segmento
    filho.wait().unwrap();

    // com o receptor fora do ar os eventos ficam na fila
    let (ok, resumo) = rodar(&cfg);
    assert!(!ok && resumo["envio_ok"] == false, "{resumo}");
    assert!(resumo["fila_eventos"].as_u64().unwrap() >= 10_000, "a fila perdeu eventos: {resumo}");

    // o receptor volta: chegam todos
    let s = subir(d.path(), None);
    let porta = s.addr.clone();
    std::fs::write(&cfg, std::fs::read_to_string(&cfg).unwrap().replace(&morta, &porta)).unwrap();
    let (ok, resumo) = rodar(&cfg);
    assert!(ok && resumo["fila_eventos"] == 0, "{resumo}");
    let evs = eventos(&s.saida);
    let mut ids = std::collections::HashSet::new();
    for e in &evs {
        assert!(ids.insert(e.id.clone()), "evento duplicado {}", e.id);
    }
    assert_eq!(evs.iter().filter(|e| e.dispositivo == "d-filho").count(), 10_000);
}

// CA5 gestao/agente-beta
#[test]
fn limite_de_1_mb_descarta_primeiro_saude_recursos() {
    let d = tempfile::tempdir().unwrap();
    let mut f = fila::Fila::abrir(fila::Config { dir: d.path().into(), limite_bytes: 1024 * 1024, max_segmento_bytes: 64 * 1024 }).unwrap();
    // 1.200 eventos de cada tipo passam folgado de 1 MB juntos
    let mut enviados = std::collections::BTreeMap::<String, u64>::new();
    for i in 0..3_600u64 {
        let (tipo, linha) = evento_do_filho(i);
        f.empilhar(&tipo, &linha).unwrap();
        *enviados.entry(tipo).or_default() += 1;
    }
    let e = f.estatisticas();
    assert!(e.bytes <= 1024 * 1024 && e.descartados > 0, "{e:?}");
    f.selar();
    let mut vivos = std::collections::BTreeMap::<String, u64>::new();
    while let Some(l) = f.proximo_lote(8 * 1024 * 1024).unwrap() {
        for linha in &l.linhas {
            *vivos.entry(Evento::de_linha(linha).unwrap().tipo).or_default() += 1;
        }
        f.confirmar(l).unwrap();
    }
    assert!(vivos["saude.recursos"] < enviados["saude.recursos"], "saude deveria ter perdido eventos: {vivos:?}");
    assert_eq!(vivos["agente.estado"], enviados["agente.estado"], "so saude e descartada primeiro: {vivos:?}");
    assert_eq!(vivos["saas.uso"], enviados["saas.uso"], "so saude e descartada primeiro: {vivos:?}");
    assert_eq!(e.descartados, enviados["saude.recursos"] - vivos["saude.recursos"]);
}
