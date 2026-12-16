mod pki;
use contrato::{Evento, Origem};
use envio::{receptor, tls, Cliente, ConfigCliente, ErroEnvio};
use serde_json::json;
use std::net::TcpListener;
use std::path::Path;
use std::sync::{atomic::{AtomicBool, Ordering}, Arc};
use std::time::Duration;

struct Servidor {
    addr: String,
    saida: std::path::PathBuf,
    parar: Arc<AtomicBool>,
}
impl Drop for Servidor {
    fn drop(&mut self) {
        self.parar.store(true, Ordering::Relaxed);
    }
}

fn subir(d: &Path, tls: Option<Arc<rustls::ServerConfig>>) -> Servidor {
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap().to_string();
    let saida = d.join("recebido.ndjson");
    let parar = Arc::new(AtomicBool::new(false));
    let (c, p) = (receptor::Config { saida: saida.clone(), tls }, parar.clone());
    std::thread::spawn(move || receptor::servir(l, c, p).unwrap());
    Servidor { addr, saida, parar }
}

fn linha(n: u64) -> String {
    Evento::novo("betim", "d-1", Origem::Agente, "agente.estado",
        json!({"versao":"0.1.0","fila_eventos":n,"fila_bytes":0,"erros_envio":0,"descartados":0,"uptime_s":1})).para_linha()
}

fn cfg(endpoint: String) -> ConfigCliente {
    ConfigCliente { endpoint, ca: None, cert_cliente: None, chave_cliente: None, timeout: Duration::from_secs(5) }
}

#[test]
fn http_local_entrega_e_grava_ndjson() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let c = Cliente::novo(&cfg(format!("http://{}", s.addr))).unwrap();
    c.enviar(&[linha(1), linha(2)]).unwrap();
    c.enviar(&[linha(3)]).unwrap(); // reaproveita a conexao
    let t = std::fs::read_to_string(&s.saida).unwrap();
    assert_eq!(t.lines().count(), 3);
    assert!(t.lines().all(|l| Evento::de_linha(l).is_ok()));
}

#[test]
fn receptor_recusa_evento_com_campo_proibido() {
    let d = tempfile::tempdir().unwrap();
    let s = subir(d.path(), None);
    let c = Cliente::novo(&cfg(format!("http://{}", s.addr))).unwrap();
    let mut v: serde_json::Value = serde_json::from_str(&linha(1)).unwrap();
    v["dados"]["usuario"] = json!("fulano");
    let r = c.enviar(&[v.to_string()]);
    assert!(matches!(r, Err(ErroEnvio::Permanente(422, _))), "{r:?}");
    assert!(std::fs::read_to_string(&s.saida).unwrap().is_empty());
}

#[test]
fn servidor_fora_do_ar_e_erro_temporario() {
    let l = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = l.local_addr().unwrap();
    drop(l);
    let c = Cliente::novo(&cfg(format!("http://{addr}"))).unwrap();
    assert!(matches!(c.enviar(&[linha(1)]), Err(ErroEnvio::Temporario(_))));
}

#[test]
fn mtls_aceita_cliente_com_certificado_da_ca() {
    let d = tempfile::tempdir().unwrap();
    let p = pki::gerar(d.path());
    let t = tls::config_servidor(&p.servidor_cert, &p.servidor_chave, Some(&p.ca)).unwrap();
    let s = subir(d.path(), Some(Arc::new(t)));
    let mut c = cfg(format!("https://{}", s.addr));
    c.ca = Some(p.ca.clone());
    c.cert_cliente = Some(p.cliente_cert.clone());
    c.chave_cliente = Some(p.cliente_chave.clone());
    Cliente::novo(&c).unwrap().enviar(&[linha(1)]).unwrap();
    assert_eq!(std::fs::read_to_string(&s.saida).unwrap().lines().count(), 1);
}

#[test]
fn mtls_recusa_sem_certificado_e_com_certificado_de_outra_ca() {
    let d = tempfile::tempdir().unwrap();
    let p = pki::gerar(d.path());
    let t = tls::config_servidor(&p.servidor_cert, &p.servidor_chave, Some(&p.ca)).unwrap();
    let s = subir(d.path(), Some(Arc::new(t)));
    let mut sem = cfg(format!("https://{}", s.addr));
    sem.ca = Some(p.ca.clone());
    let r = Cliente::novo(&sem).unwrap().enviar(&[linha(1)]);
    assert!(matches!(r, Err(ErroEnvio::Temporario(_))), "sem certificado: {r:?}");
    let mut intruso = sem.clone();
    intruso.cert_cliente = Some(p.outra_ca_cliente_cert.clone());
    intruso.chave_cliente = Some(p.outra_ca_cliente_chave.clone());
    let r = Cliente::novo(&intruso).unwrap().enviar(&[linha(1)]);
    assert!(matches!(r, Err(ErroEnvio::Temporario(_))), "outra CA: {r:?}");
    assert!(std::fs::read_to_string(&s.saida).unwrap().is_empty());
}

#[test]
fn tls_sem_mtls_e_cliente_nao_confia_em_ca_desconhecida() {
    let d = tempfile::tempdir().unwrap();
    let p = pki::gerar(d.path());
    let t = tls::config_servidor(&p.servidor_cert, &p.servidor_chave, None).unwrap();
    let s = subir(d.path(), Some(Arc::new(t)));
    let mut c = cfg(format!("https://{}", s.addr));
    c.ca = Some(p.ca.clone());
    Cliente::novo(&c).unwrap().enviar(&[linha(1)]).unwrap();
    c.ca = None; // raizes publicas: a CA de teste nao esta la
    assert!(matches!(Cliente::novo(&c).unwrap().enviar(&[linha(2)]), Err(ErroEnvio::Temporario(_))));
}
