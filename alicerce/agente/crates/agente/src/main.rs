//! BETA Agente. Uso:
//!   beta-agente [--config ARQ.toml] [--uma-vez]   (--uma-vez: um ciclo, imprime o resumo e sai)
//!   beta-agente --servico                         (Windows: executa sob o Gerenciador de Servicos)
//!   beta-agente --versao
use agente::{config, Agente, Config};
use std::path::PathBuf;
use std::sync::mpsc;

#[cfg(windows)]
mod servico;

fn main() {
    let mut cfg_path: Option<PathBuf> = None;
    let (mut uma_vez, mut servico) = (false, false);
    let mut args = std::env::args().skip(1);
    while let Some(a) = args.next() {
        match a.as_str() {
            "--config" => cfg_path = args.next().map(PathBuf::from),
            "--uma-vez" => uma_vez = true,
            "--servico" => servico = true,
            "--versao" => {
                println!("beta-agente {}", agente::VERSAO);
                return;
            }
            _ => {
                eprintln!("uso: beta-agente [--config ARQ.toml] [--uma-vez] [--servico] [--versao]");
                std::process::exit(2);
            }
        }
    }
    let cfg_path = cfg_path.unwrap_or_else(config::config_padrao);
    let cfg = Config::carregar(&cfg_path).unwrap_or_else(|e| {
        eprintln!("config: {e}");
        std::process::exit(1);
    });
    if servico {
        #[cfg(windows)]
        {
            if let Err(e) = servico::rodar(cfg) {
                eprintln!("servico: {e}");
                std::process::exit(1);
            }
            return;
        }
        #[cfg(not(windows))]
        {
            eprintln!("--servico so existe no Windows");
            std::process::exit(2);
        }
    }
    let mut ag = Agente::novo(cfg).unwrap_or_else(|e| {
        eprintln!("{e}");
        std::process::exit(1);
    });
    if uma_vez {
        let r = ag.uma_vez();
        println!("{}", serde_json::to_string(&r).expect("resumo serializa"));
        std::process::exit(if r.envio_ok { 0 } else { 1 });
    }
    // Sem tratamento de sinais: SIGTERM encerra o processo, e a fila ja esta no disco.
    let (_tx, rx) = mpsc::channel::<()>();
    ag.executar(rx);
}
