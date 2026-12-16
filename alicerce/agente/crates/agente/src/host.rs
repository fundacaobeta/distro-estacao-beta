//! `beta-agente-host`: host de mensagens nativas `br.beta.agente`. O navegador inicia este processo
//! (stdin/stdout com prefixo de 4 bytes). A config vem de `BETA_AGENTE_CONFIG` ou do caminho padrao do SO.
//! Os argumentos que o navegador passa (origem da extensao, `--parent-window`) sao ignorados.
use agente::{config, spool::Spool, Config};

fn main() {
    let cfg = Config::carregar(&config::config_padrao()).unwrap_or_else(|e| {
        eprintln!("config: {e}");
        std::process::exit(1);
    });
    let mut destino = Spool::da_config(&cfg).unwrap_or_else(|e| {
        eprintln!("spool: {e}");
        std::process::exit(1);
    });
    let (mut ent, mut sai) = (std::io::stdin().lock(), std::io::stdout().lock());
    if let Err(e) = nativo::servir(&mut ent, &mut sai, &mut destino) {
        eprintln!("host: {e}");
        std::process::exit(1);
    }
}
