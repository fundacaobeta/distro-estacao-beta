//! Montagem das configuracoes rustls (cliente e servidor) a partir de arquivos PEM.
use rustls::pki_types::pem::PemObject;
use rustls::pki_types::{CertificateDer, PrivateKeyDer};
use rustls::server::WebPkiClientVerifier;
use rustls::{ClientConfig, RootCertStore, ServerConfig};
use std::path::Path;
use std::sync::Arc;

/// O aviso de descontinuacao trata de criptografia pos-quantica; o PoC usa o provedor ring padrao.
#[allow(deprecated)]
fn provedor() -> Arc<rustls::crypto::CryptoProvider> {
    Arc::new(rustls::crypto::ring::default_provider())
}

pub fn certificados(p: &Path) -> Result<Vec<CertificateDer<'static>>, String> {
    CertificateDer::pem_file_iter(p)
        .map_err(|e| format!("{}: {e}", p.display()))?
        .collect::<Result<Vec<_>, _>>()
        .map_err(|e| format!("{}: {e}", p.display()))
}

pub fn chave(p: &Path) -> Result<PrivateKeyDer<'static>, String> {
    PrivateKeyDer::from_pem_file(p).map_err(|e| format!("{}: {e}", p.display()))
}

fn raizes(ca: Option<&Path>) -> Result<RootCertStore, String> {
    let mut r = RootCertStore::empty();
    match ca {
        Some(p) => {
            for c in certificados(p)? {
                r.add(c).map_err(|e| format!("CA invalida: {e}"))?;
            }
        }
        None => r.extend(webpki_roots::TLS_SERVER_ROOTS.iter().cloned()),
    }
    Ok(r)
}

/// Cliente: CA propria opcional (senao, raizes publicas) e certificado de cliente opcional (mTLS).
pub fn config_cliente(ca: Option<&Path>, cert: Option<&Path>, chave_p: Option<&Path>) -> Result<ClientConfig, String> {
    let b = ClientConfig::builder_with_provider(provedor())
        .with_safe_default_protocol_versions()
        .map_err(|e| e.to_string())?
        .with_root_certificates(raizes(ca)?);
    match (cert, chave_p) {
        (Some(c), Some(k)) => b.with_client_auth_cert(certificados(c)?, chave(k)?).map_err(|e| e.to_string()),
        (None, None) => Ok(b.with_no_client_auth()),
        _ => Err("mTLS exige certificado e chave juntos".into()),
    }
}

/// Servidor de teste: se `ca_cliente` vier, exige certificado de cliente assinado por ela.
pub fn config_servidor(cert: &Path, chave_p: &Path, ca_cliente: Option<&Path>) -> Result<ServerConfig, String> {
    let b = ServerConfig::builder_with_provider(provedor())
        .with_safe_default_protocol_versions()
        .map_err(|e| e.to_string())?;
    let b = match ca_cliente {
        Some(ca) => {
            let v = WebPkiClientVerifier::builder_with_provider(Arc::new(raizes(Some(ca))?), provedor())
                .build()
                .map_err(|e| e.to_string())?;
            b.with_client_cert_verifier(v)
        }
        None => b.with_no_client_auth(),
    };
    b.with_single_cert(certificados(cert)?, chave(chave_p)?).map_err(|e| e.to_string())
}
