use crate::tls;
use flate2::{write::GzEncoder, Compression};
use std::io::Write;
use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;

#[derive(Clone, Debug)]
pub struct ConfigCliente {
    /// Base do backend, por exemplo `https://control.prefeitura.example` (ou `http://127.0.0.1:porta` em teste).
    pub endpoint: String,
    /// CA que assina o servidor. Sem ela, usa as raizes publicas (webpki-roots).
    pub ca: Option<PathBuf>,
    /// Certificado e chave do dispositivo, para mTLS.
    pub cert_cliente: Option<PathBuf>,
    pub chave_cliente: Option<PathBuf>,
    pub timeout: Duration,
}

#[derive(Debug, PartialEq, Eq)]
pub enum ErroEnvio {
    /// Rede, TLS, 5xx, 408 ou 429: vale repetir com backoff.
    Temporario(String),
    /// 4xx: o servidor recusou o conteudo; repetir nao adianta.
    Permanente(u16, String),
}

impl std::fmt::Display for ErroEnvio {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            ErroEnvio::Temporario(m) => write!(f, "falha temporaria: {m}"),
            ErroEnvio::Permanente(c, m) => write!(f, "recusado (HTTP {c}): {m}"),
        }
    }
}

pub struct Cliente {
    agente: ureq::Agent,
    url: String,
}

impl Cliente {
    pub fn novo(cfg: &ConfigCliente) -> Result<Cliente, String> {
        let mut b = ureq::AgentBuilder::new().timeout(cfg.timeout).max_idle_connections(1);
        let https = cfg.endpoint.starts_with("https://");
        if https {
            let tls = tls::config_cliente(cfg.ca.as_deref(), cfg.cert_cliente.as_deref(), cfg.chave_cliente.as_deref())?;
            b = b.tls_config(Arc::new(tls));
        } else if cfg.cert_cliente.is_some() {
            return Err("mTLS exige endpoint https".into());
        }
        Ok(Cliente { agente: b.build(), url: format!("{}/v1/eventos", cfg.endpoint.trim_end_matches('/')) })
    }

    /// Envia linhas NDJSON em um POST com corpo gzip.
    pub fn enviar(&self, linhas: &[String]) -> Result<(), ErroEnvio> {
        let mut gz = GzEncoder::new(Vec::new(), Compression::new(6));
        for l in linhas {
            gz.write_all(l.as_bytes()).and_then(|_| gz.write_all(b"\n")).map_err(|e| ErroEnvio::Temporario(e.to_string()))?;
        }
        let corpo = gz.finish().map_err(|e| ErroEnvio::Temporario(e.to_string()))?;
        let r = self
            .agente
            .post(&self.url)
            .set("Content-Type", "application/x-ndjson")
            .set("Content-Encoding", "gzip")
            .send_bytes(&corpo);
        match r {
            Ok(_) => Ok(()),
            Err(ureq::Error::Status(c, _)) if c == 408 || c == 429 || c >= 500 => {
                Err(ErroEnvio::Temporario(format!("HTTP {c}")))
            }
            Err(ureq::Error::Status(c, resp)) => {
                Err(ErroEnvio::Permanente(c, resp.into_string().unwrap_or_default().chars().take(200).collect()))
            }
            Err(e) => Err(ErroEnvio::Temporario(e.to_string())),
        }
    }
}
