use serde::Deserialize;
use std::path::{Path, PathBuf};

#[derive(Deserialize, Debug, Clone)]
#[serde(deny_unknown_fields)]
pub struct Config {
    pub tenant: String,
    /// Id estavel do dispositivo (nao e serial nem hostname). Se faltar, o agente gera e guarda em `dir_dados`.
    #[serde(default)]
    pub dispositivo: Option<String>,
    #[serde(default = "dir_dados_padrao")]
    pub dir_dados: PathBuf,
    pub envio: Envio,
    #[serde(default)]
    pub intervalos: Intervalos,
    #[serde(default)]
    pub fila: Fila,
    #[serde(default)]
    pub extensao: Extensao,
    /// Raiz do sistema onde ficam `etc/estacao-beta` e `var/lib/estacao-beta` (padrao `/`; outra raiz so em teste).
    #[serde(default = "raiz_padrao")]
    pub raiz_estacao: PathBuf,
}

#[derive(Deserialize, Debug, Clone)]
#[serde(deny_unknown_fields)]
pub struct Envio {
    /// Base do backend, por exemplo `https://control.prefeitura.example`.
    pub endpoint: String,
    pub ca: Option<PathBuf>,
    pub cert_cliente: Option<PathBuf>,
    pub chave_cliente: Option<PathBuf>,
    #[serde(default = "d15")]
    pub timeout_s: u64,
    #[serde(default = "d5")]
    pub backoff_min_s: u64,
    #[serde(default = "d900")]
    pub backoff_max_s: u64,
}

#[derive(Deserialize, Debug, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Intervalos {
    /// Amostragem de CPU, RAM e disco.
    pub amostra_s: u64,
    /// Janela de agregacao de `saude.recursos`.
    pub janela_saude_s: u64,
    /// Envio da fila ao backend.
    pub envio_s: u64,
    /// Reverificacao do inventario (so emite se mudou).
    pub inventario_s: u64,
    /// Emissao de `agente.estado`.
    pub estado_s: u64,
}

impl Default for Intervalos {
    fn default() -> Self {
        Intervalos { amostra_s: 60, janela_saude_s: 300, envio_s: 60, inventario_s: 3600, estado_s: 3600 }
    }
}

#[derive(Deserialize, Debug, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Fila {
    pub limite_mb: u64,
    pub segmento_kb: u64,
}

impl Default for Fila {
    fn default() -> Self {
        Fila { limite_mb: 50, segmento_kb: 256 }
    }
}

#[derive(Deserialize, Debug, Clone)]
#[serde(deny_unknown_fields, default)]
pub struct Extensao {
    pub coleta_saas: bool,
    /// Dominios (eTLD+1) que a extensao pode reportar.
    pub catalogo_aprovado: Vec<String>,
}

impl Default for Extensao {
    fn default() -> Self {
        Extensao { coleta_saas: true, catalogo_aprovado: vec![] }
    }
}

fn raiz_padrao() -> PathBuf { "/".into() }
fn d5() -> u64 { 5 }
fn d15() -> u64 { 15 }
fn d900() -> u64 { 900 }

pub fn dir_dados_padrao() -> PathBuf {
    if cfg!(windows) {
        PathBuf::from(std::env::var_os("ProgramData").unwrap_or_else(|| r"C:\ProgramData".into())).join("BetaAgente")
    } else if cfg!(target_os = "macos") {
        "/Library/Application Support/BetaAgente".into()
    } else {
        "/var/lib/beta-agente".into()
    }
}

pub fn config_padrao() -> PathBuf {
    if let Some(p) = std::env::var_os("BETA_AGENTE_CONFIG") {
        return p.into();
    }
    if cfg!(windows) {
        dir_dados_padrao().join("agente.toml")
    } else if cfg!(target_os = "macos") {
        "/Library/Application Support/BetaAgente/agente.toml".into()
    } else {
        "/etc/beta-agente/agente.toml".into()
    }
}

impl Config {
    pub fn carregar(p: &Path) -> Result<Config, String> {
        let t = std::fs::read_to_string(p).map_err(|e| format!("{}: {e}", p.display()))?;
        Self::de_texto(&t).map_err(|e| format!("{}: {e}", p.display()))
    }

    pub fn de_texto(t: &str) -> Result<Config, String> {
        let c: Config = toml::from_str(t).map_err(|e| e.to_string())?;
        if c.tenant.trim().is_empty() {
            return Err("tenant vazio".into());
        }
        let i = &c.intervalos;
        if [i.amostra_s, i.janela_saude_s, i.envio_s, i.inventario_s, i.estado_s].contains(&0) {
            return Err("intervalos precisam ser maiores que zero".into());
        }
        Ok(c)
    }

    pub fn dir_fila(&self) -> PathBuf {
        self.dir_dados.join("fila")
    }
    pub fn dir_entrada(&self) -> PathBuf {
        self.dir_dados.join("entrada")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn minimo_e_padroes() {
        let c = Config::de_texto("tenant='betim'\n[envio]\nendpoint='https://x.example'\n").unwrap();
        assert_eq!(c.intervalos.envio_s, 60);
        assert_eq!(c.fila.limite_mb, 50);
        assert!(c.extensao.coleta_saas);
    }

    #[test]
    fn recusa_campo_desconhecido_e_intervalo_zero() {
        assert!(Config::de_texto("tenant='b'\nfoo=1\n[envio]\nendpoint='x'\n").is_err());
        assert!(Config::de_texto("tenant='b'\n[envio]\nendpoint='x'\n[intervalos]\nenvio_s=0\n").is_err());
        assert!(Config::de_texto("tenant=''\n[envio]\nendpoint='x'\n").is_err());
    }
}
