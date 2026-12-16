//! Receptor de teste local. Uso:
//!   receptor-teste --saida eventos.ndjson [--escutar 127.0.0.1:0]
//!                  [--cert servidor.pem --chave servidor.key [--ca-cliente ca.pem]]
//! Imprime `escutando <endereco>` na saida padrao quando pronto. Nao e para producao.
use std::net::TcpListener;
use std::path::PathBuf;
use std::sync::{atomic::AtomicBool, Arc};

fn main() {
    let mut a = std::env::args().skip(1);
    let (mut saida, mut escutar, mut cert, mut chave, mut ca) = (None, "127.0.0.1:0".to_string(), None, None, None);
    while let Some(k) = a.next() {
        let v = a.next();
        match (k.as_str(), v) {
            ("--saida", Some(v)) => saida = Some(PathBuf::from(v)),
            ("--escutar", Some(v)) => escutar = v,
            ("--cert", Some(v)) => cert = Some(PathBuf::from(v)),
            ("--chave", Some(v)) => chave = Some(PathBuf::from(v)),
            ("--ca-cliente", Some(v)) => ca = Some(PathBuf::from(v)),
            _ => {
                eprintln!("uso: receptor-teste --saida ARQ [--escutar ADDR] [--cert PEM --chave PEM [--ca-cliente PEM]]");
                std::process::exit(2);
            }
        }
    }
    let Some(saida) = saida else {
        eprintln!("falta --saida");
        std::process::exit(2);
    };
    let tls = match (cert, chave) {
        (Some(c), Some(k)) => Some(Arc::new(envio::tls::config_servidor(&c, &k, ca.as_deref()).unwrap_or_else(|e| {
            eprintln!("TLS: {e}");
            std::process::exit(1);
        }))),
        (None, None) => None,
        _ => {
            eprintln!("--cert e --chave andam juntos");
            std::process::exit(2);
        }
    };
    let l = TcpListener::bind(&escutar).unwrap_or_else(|e| {
        eprintln!("bind {escutar}: {e}");
        std::process::exit(1);
    });
    println!("escutando {}", l.local_addr().unwrap());
    let _ = std::io::Write::flush(&mut std::io::stdout());
    if let Err(e) = envio::receptor::servir(l, envio::receptor::Config { saida, tls }, Arc::new(AtomicBool::new(false))) {
        eprintln!("erro: {e}");
        std::process::exit(1);
    }
}
