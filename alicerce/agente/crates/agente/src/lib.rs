//! Nucleo do BETA Agente: ciclo de coleta, fila e envio.
pub mod config;
pub mod spool;
pub mod nucleo;

pub use config::Config;
pub use nucleo::{Agente, Resumo};

pub const VERSAO: &str = env!("CARGO_PKG_VERSION");
