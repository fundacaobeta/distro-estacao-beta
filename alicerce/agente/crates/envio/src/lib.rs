//! Envio HTTPS (rustls) com mTLS opcional e backoff, e um receptor de teste.
pub mod backoff;
pub mod cliente;
pub mod receptor;
pub mod tls;

pub use backoff::Backoff;
pub use rustls;
pub use cliente::{Cliente, ConfigCliente, ErroEnvio};
