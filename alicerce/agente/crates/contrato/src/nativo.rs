//! Mensagens nativas entre a extensao e o agente (host `br.beta.agente`).
use super::{erro, ErroContrato};
use serde::{Deserialize, Serialize};
use serde_json::Value;

pub const VERSAO: u8 = 1;
pub const MAX_EVENTOS_POR_MENSAGEM: usize = 256;
pub const HOST: &str = "br.beta.agente";

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Operacao {
    Eventos,
    Config,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct EventoEntrada {
    pub tipo: String,
    pub dados: Value,
}

/// Extensao -> agente.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Mensagem {
    pub v: u8,
    pub op: Operacao,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub eventos: Option<Vec<EventoEntrada>>,
}

impl Mensagem {
    pub fn validar(&self) -> Result<(), ErroContrato> {
        if self.v != VERSAO {
            return erro("versao de mensagem nao suportada");
        }
        match (self.op, &self.eventos) {
            (Operacao::Eventos, Some(e)) if e.len() <= MAX_EVENTOS_POR_MENSAGEM => Ok(()),
            (Operacao::Eventos, Some(_)) => erro("mais de 256 eventos na mensagem"),
            (Operacao::Eventos, None) => erro("op eventos exige o campo eventos"),
            (Operacao::Config, None) => Ok(()),
            (Operacao::Config, Some(_)) => erro("op config nao leva eventos"),
        }
    }
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Coleta {
    pub saas: bool,
}

/// Agente -> extensao, resposta a `op: config`.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct RespostaConfig {
    pub v: u8,
    pub catalogo_aprovado: Vec<String>,
    pub coleta: Coleta,
}

/// Agente -> extensao, resposta a `op: eventos`: `{"v":1,"ok":true}`. Sem `ok:true` a extensao
/// mantem os eventos na fila e reenvia (por isso o agente deduplica; veja `Agente::ingerir_entrada`).
/// Eventos que violam o contrato sao descartados e ainda assim recebem `ok:true`: reenviar nao adianta.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct RespostaEventos {
    pub v: u8,
    pub ok: bool,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct RespostaErro {
    pub v: u8,
    pub erro: String,
}
