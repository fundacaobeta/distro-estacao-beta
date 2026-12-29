//! Contrato `beta.telemetria/v1` e protocolo de mensagens nativas (`br.beta.agente`).
//! O dono do contrato e `gestao/agente-beta`; a extensao e o backend so consomem.
pub mod dados;
pub mod nativo;

use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::fmt;

pub const SCHEMA: &str = "beta.telemetria/v1";
pub const TIPOS: &[&str] = &[
    "inventario.hardware",
    "inventario.software",
    "saude.recursos",
    "conformidade.politica",
    "saas.uso",
    "saas.login",
    "agente.estado",
    "evento_trava",
];

/// Nomes de campo que nunca podem aparecer em `dados`, em qualquer nivel (privacidade).
pub const CAMPOS_PROIBIDOS: &[&str] = &[
    "url", "uri", "href", "titulo", "title", "email", "e-mail", "e_mail", "usuario", "user", "username",
    "login_name", "senha", "password", "conteudo", "texto", "pessoa", "cpf", "hostname", "serial",
];

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum Origem {
    Agente,
    Extensao,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Evento {
    pub schema: String,
    pub id: String,
    pub ts: String,
    pub tenant: String,
    pub dispositivo: String,
    pub origem: Origem,
    pub tipo: String,
    pub dados: Value,
}

#[derive(Debug, PartialEq, Eq)]
pub struct ErroContrato(pub String);

impl fmt::Display for ErroContrato {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}
impl std::error::Error for ErroContrato {}

fn erro<T>(m: impl Into<String>) -> Result<T, ErroContrato> {
    Err(ErroContrato(m.into()))
}

/// Hora atual em RFC 3339 UTC, por exemplo `2026-12-15T10:00:00Z`.
pub fn agora_rfc3339() -> String {
    rfc3339(time::OffsetDateTime::now_utc())
}

pub fn rfc3339(t: time::OffsetDateTime) -> String {
    t.replace_nanosecond(0)
        .unwrap_or(t)
        .format(&time::format_description::well_known::Rfc3339)
        .expect("RFC 3339 sempre formata")
}

impl Evento {
    /// Monta um evento completo (id UUID v7 e ts atuais).
    pub fn novo(tenant: &str, dispositivo: &str, origem: Origem, tipo: &str, dados: Value) -> Evento {
        Evento {
            schema: SCHEMA.into(),
            id: uuid::Uuid::now_v7().to_string(),
            ts: agora_rfc3339(),
            tenant: tenant.into(),
            dispositivo: dispositivo.into(),
            origem,
            tipo: tipo.into(),
            dados,
        }
    }

    pub fn para_linha(&self) -> String {
        serde_json::to_string(self).expect("Evento serializa")
    }

    /// Interpreta uma linha NDJSON e valida o evento inteiro.
    pub fn de_linha(linha: &str) -> Result<Evento, ErroContrato> {
        let ev: Evento = serde_json::from_str(linha).map_err(|e| ErroContrato(e.to_string()))?;
        ev.validar()?;
        Ok(ev)
    }

    pub fn validar(&self) -> Result<(), ErroContrato> {
        if self.schema != SCHEMA {
            return erro(format!("schema deve ser {SCHEMA}"));
        }
        let id = uuid::Uuid::parse_str(&self.id).map_err(|_| ErroContrato("id nao e UUID".into()))?;
        if id.get_version_num() != 7 {
            return erro("id deve ser UUID v7");
        }
        time::OffsetDateTime::parse(&self.ts, &time::format_description::well_known::Rfc3339)
            .map_err(|_| ErroContrato("ts nao e RFC 3339".into()))?;
        if self.tenant.is_empty() || self.tenant.len() > 128 {
            return erro("tenant vazio ou longo demais");
        }
        if self.dispositivo.is_empty() || self.dispositivo.len() > 128 {
            return erro("dispositivo vazio ou longo demais");
        }
        let da_extensao = self.tipo.starts_with("saas.");
        if da_extensao != (self.origem == Origem::Extensao) {
            return erro("tipo saas.* exige origem extensao, e os demais exigem origem agente");
        }
        validar_dados(&self.tipo, &self.dados)
    }
}

/// Valida `dados` de um tipo: sem campos proibidos, sem campos desconhecidos, tipos corretos.
pub fn validar_dados(tipo: &str, dados: &Value) -> Result<(), ErroContrato> {
    if let Some(c) = campo_proibido(dados) {
        return erro(format!("campo proibido por privacidade: {c}"));
    }
    fn p<T: serde::de::DeserializeOwned>(d: &Value) -> Result<(), ErroContrato> {
        serde_json::from_value::<T>(d.clone()).map(|_| ()).map_err(|e| ErroContrato(e.to_string()))
    }
    use dados::*;
    match tipo {
        "inventario.hardware" => p::<Hardware>(dados),
        "inventario.software" => p::<Software>(dados),
        "saude.recursos" => p::<SaudeRecursos>(dados),
        "conformidade.politica" => p::<ConformidadePolitica>(dados),
        "agente.estado" => p::<AgenteEstado>(dados),
        "evento_trava" => {
            p::<EventoTrava>(dados)?;
            evento_trava_valido(dados)
        }
        "saas.uso" => {
            p::<SaasUso>(dados)?;
            dominio_valido(dados)
        }
        "saas.login" => {
            p::<SaasLogin>(dados)?;
            dominio_valido(dados)
        }
        outro => erro(format!("tipo desconhecido: {outro}")),
    }
}

fn evento_trava_valido(d: &Value) -> Result<(), ErroContrato> {
    let codigo_ok = d.get("codigo").and_then(Value::as_str).map_or(true, |c| {
        (1..=64).contains(&c.len()) && c.bytes().all(|b| b.is_ascii_alphanumeric() || b"._:-".contains(&b))
    });
    let ocorr_ok = d.get("ocorrencias").and_then(Value::as_u64).map_or(true, |n| n >= 1);
    if codigo_ok && ocorr_ok {
        Ok(())
    } else {
        erro("evento_trava: codigo fora do padrao ou ocorrencias menor que 1")
    }
}

fn dominio_valido(d: &Value) -> Result<(), ErroContrato> {
    let s = d.get("dominio").and_then(Value::as_str).unwrap_or("");
    let ok = s.len() <= 253
        && s.contains('.')
        && !s.starts_with('.')
        && !s.ends_with('.')
        && s.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'.' || b == b'-');
    if ok {
        Ok(())
    } else {
        erro("dominio deve ser so o eTLD+1 em minusculas, sem esquema, caminho ou porta")
    }
}

/// Devolve o primeiro nome de campo proibido encontrado em qualquer nivel.
pub fn campo_proibido(v: &Value) -> Option<String> {
    match v {
        Value::Object(m) => {
            for (k, vv) in m {
                if CAMPOS_PROIBIDOS.contains(&k.to_lowercase().as_str()) {
                    return Some(k.clone());
                }
                if let Some(c) = campo_proibido(vv) {
                    return Some(c);
                }
            }
            None
        }
        Value::Array(a) => a.iter().find_map(campo_proibido),
        _ => None,
    }
}
