//! Carga (`dados`) de cada tipo de evento. Todos os structs recusam campos desconhecidos:
//! e isso, junto com a varredura de `CAMPOS_PROIBIDOS`, impede que url, titulo, email ou usuario passem.
use serde::{Deserialize, Serialize};

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Cpu {
    pub modelo: String,
    pub nucleos_fisicos: Option<u32>,
    pub nucleos_logicos: u32,
    pub arquitetura: String,
    /// Nivel de microarquitetura x86-64 (1 a 4). So existe em x86-64.
    pub nivel_x86_64: Option<u8>,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum TipoDisco {
    Ssd,
    Hdd,
    Desconhecido,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Disco {
    pub tipo: TipoDisco,
    pub total_mb: u64,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct So {
    /// linux, windows ou macos.
    pub familia: String,
    pub nome: String,
    pub versao: String,
    pub kernel: Option<String>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Hardware {
    pub cpu: Cpu,
    pub ram_total_mb: u64,
    pub discos: Vec<Disco>,
    pub so: So,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum OrigemSoftware {
    Dpkg,
    Rpm,
    Registro,
    Aplicativos,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct ItemSoftware {
    pub nome: String,
    pub versao: Option<String>,
    pub origem: OrigemSoftware,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Software {
    pub itens: Vec<ItemSoftware>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct SaudeRecursos {
    pub janela_inicio: String,
    pub janela_fim: String,
    pub amostras: u32,
    pub cpu_pct_media: f32,
    pub cpu_pct_max: f32,
    pub ram_pct_media: f32,
    pub ram_pct_max: f32,
    pub disco_pct_max: f32,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum EstadoPolitica {
    Aplicada,
    Divergente,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct ConformidadePolitica {
    pub politica: String,
    pub estado: EstadoPolitica,
    pub codigo: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub edicao: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub versao: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub hash_configuracao: Option<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub travas_ativas: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub pendencias: Vec<String>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct SaasUso {
    /// eTLD+1, por exemplo `exemplo.com.br`. Nunca URL.
    pub dominio: String,
    pub contagem: u32,
    pub janela_inicio: String,
    pub janela_fim: String,
    /// Dominio esta no catalogo aprovado do tenant (opcional).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub aprovado: Option<bool>,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum MetodoLogin {
    Senha,
    Oauth,
    Sso,
    Desconhecido,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct SaasLogin {
    pub dominio: String,
    pub contagem: u32,
    pub janela_inicio: String,
    pub janela_fim: String,
    pub metodo: MetodoLogin,
    /// Dominio esta no catalogo aprovado do tenant (opcional).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub aprovado: Option<bool>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct AgenteEstado {
    pub versao: String,
    pub fila_eventos: u64,
    pub fila_bytes: u64,
    pub erros_envio: u64,
    pub descartados: u64,
    pub uptime_s: u64,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum TipoTrava {
    Fapolicyd,
    Usbguard,
    Sudo,
    Polkit,
    Politica,
    BootUsb,
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum FonteTrava {
    Journal,
    AuditLog,
}

/// Evento de trava (acrescimo aditivo ao v1). Maquina e horario vem do envelope.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct EventoTrava {
    pub trava: TipoTrava,
    pub fonte: FonteTrava,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub codigo: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub ocorrencias: Option<u64>,
}
