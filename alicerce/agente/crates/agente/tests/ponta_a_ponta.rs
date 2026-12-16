//! Agente (binario real) -> receptor de teste (em processo), em HTTP local e em mTLS.
mod pki;
use contrato::Evento;
use envio::{receptor, tls};
use std::net::TcpListener;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::{atomic::{AtomicBool, Ordering}, Arc};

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

fn config(d: &Path, endpoint: &str, extra_envio: &str) -> PathBuf {
    let p = d.join("agente.toml");
    let t = format!(
        "tenant = 'betim-teste'\ndispositivo = 'd-teste-1'\ndir_dados = '{}'\n[envio]\nendpoint = '{endpoint}'\ntimeout_s = 5\n{extra_envio}\n",
        d.join("dados").display()
    );
    std::fs::write(&p, t).unwrap();
    p
}

fn rodar(cfg: &Path) -> (bool, String) {
    let o = Command::new(env!("CARGO_BIN_EXE_beta-agente")).arg("--config").arg(cfg).arg("--uma-vez").output().unwrap();
    (o.status.success(), String::from_utf8_lossy(&o.stdout).to_string())
}

fn tipos(saida: &Path) -> Vec<String> {
    std::fs::read_to_string(saida)
        .unwrap()
        .lines()
        .map(|l| Evento::de_linha(l).expect("evento valido").tipo)
        .collect()
}

#[test]
fn agente_entrega_ao_receptor_por_http() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let (ok, resumo) = rodar(&config(d.path(), &format!("http://{}", s.addr), ""));
    assert!(ok, "{resumo}");
    let t = tipos(&s.saida);
    for esperado in ["inventario.hardware", "saude.recursos", "agente.estado"] {
        assert!(t.iter().any(|x| x == esperado), "faltou {esperado} em {t:?}");
    }
    assert!(resumo.contains("\"envio_ok\":true") && resumo.contains("\"fila_eventos\":0"), "{resumo}");
}

#[test]
fn agente_entrega_ao_receptor_por_mtls() {
    let d = tempfile::tempdir().unwrap();
    let p = pki::gerar(d.path());
    let t = tls::config_servidor(&p.servidor_cert, &p.servidor_chave, Some(&p.ca)).unwrap();
    let s = subir(d.path(), Some(Arc::new(t)));
    let extra = format!("ca = '{}'\ncert_cliente = '{}'\nchave_cliente = '{}'", p.ca.display(), p.cliente_cert.display(), p.cliente_chave.display());
    let (ok, resumo) = rodar(&config(d.path(), &format!("https://{}", s.addr), &extra));
    assert!(ok, "{resumo}");
    assert!(tipos(&s.saida).len() >= 3);
}

#[test]
fn sem_rede_acumula_e_reenvia_depois() {
    let d = tempfile::tempdir().unwrap();
    // porta fechada: o envio falha, e os eventos ficam na fila
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let morta = l.local_addr().unwrap().to_string();
    drop(l);
    let (ok, resumo) = rodar(&config(d.path(), &format!("http://{morta}"), ""));
    assert!(!ok && resumo.contains("\"envio_ok\":false"), "{resumo}");
    assert!(!resumo.contains("\"fila_eventos\":0"), "a fila deveria reter eventos: {resumo}");
    // volta a rede: a mesma fila (mesmo dir_dados) e entregue
    let s = subir(d.path(), None);
    let (ok, resumo) = rodar(&config(d.path(), &format!("http://{}", s.addr), ""));
    assert!(ok, "{resumo}");
    assert!(tipos(&s.saida).iter().filter(|t| *t == "inventario.hardware").count() >= 2, "fila antiga + nova");
}

fn host_enviar(cfg: &Path, msg: &str) -> String {
    use std::io::Write;
    use std::process::Stdio;
    let mut host = Command::new(env!("CARGO_BIN_EXE_beta-agente-host"))
        .env("BETA_AGENTE_CONFIG", cfg)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    {
        let mut si = host.stdin.take().unwrap();
        si.write_all(&(msg.len() as u32).to_ne_bytes()).unwrap();
        si.write_all(msg.as_bytes()).unwrap();
    } // fecha stdin: o host termina apos responder
    let o = host.wait_with_output().unwrap();
    String::from_utf8_lossy(&o.stdout[4..]).to_string()
}

#[test]
fn extensao_via_host_nativo_chega_ao_receptor_sem_duplicar() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let cfg = config(d.path(), &format!("http://{}", s.addr), "");
    let ev = |dom: &str, n: u32, extra: &str| format!(r#"{{"tipo":"saas.uso","dados":{{"dominio":"{dom}","contagem":{n},"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"{extra}}}}}"#);
    let login = r#"{"tipo":"saas.login","dados":{"dominio":"exemplo.com.br","contagem":1,"metodo":"sso","aprovado":true,"janela_inicio":"2026-12-15T09:00:00Z","janela_fim":"2026-12-15T09:15:00Z"}}"#;
    let msg = format!(r#"{{"v":1,"op":"eventos","eventos":[{},{}]}}"#, ev("exemplo.com.br", 4, r#","aprovado":true"#), login);
    assert_eq!(host_enviar(&cfg, &msg), r#"{"v":1,"ok":true}"#);
    // a extensao nao viu a resposta e reenvia a mesma mensagem, mais um dominio novo
    let msg2 = format!(r#"{{"v":1,"op":"eventos","eventos":[{},{},{}]}}"#, ev("exemplo.com.br", 4, ""), login, ev("outro.com.br", 1, ""));
    assert_eq!(host_enviar(&cfg, &msg2), r#"{"v":1,"ok":true}"#);
    let (ok, resumo) = rodar(&cfg);
    assert!(ok, "{resumo}");
    let t = tipos(&s.saida);
    assert_eq!(t.iter().filter(|x| *x == "saas.uso").count(), 2, "{t:?}"); // exemplo + outro
    assert_eq!(t.iter().filter(|x| *x == "saas.login").count(), 1, "{t:?}");
    // a dedup sobrevive a reinicio do daemon: reenviar depois de ter entregue tambem nao duplica
    assert_eq!(host_enviar(&cfg, &msg), r#"{"v":1,"ok":true}"#);
    let (ok, _) = rodar(&cfg);
    assert!(ok);
    assert_eq!(tipos(&s.saida).iter().filter(|x| *x == "saas.uso").count(), 2);
}
