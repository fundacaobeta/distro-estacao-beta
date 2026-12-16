variable "realm" {
  description = "Nome do realm (beta-<ibge>). Nunca master."
  type        = string
  validation {
    condition     = can(regex("^beta-[a-z0-9][a-z0-9-]*$", var.realm))
    error_message = "o realm deve seguir beta-<ibge> ou beta-<slug-do-orgao>."
  }
}

variable "nome_exibicao" {
  type    = string
  default = null
}

variable "dominio" {
  description = "Domínio do tenant. Base das URIs de redirecionamento fixas dos clientes."
  type        = string
}

variable "grupos_beta" {
  type = list(string)
}

variable "grupos_secretaria" {
  description = "Mapa slug da secretaria para grupo sec-<slug>."
  type        = map(string)
  default     = {}
}

variable "grupos_org" {
  type    = list(string)
  default = []
}

variable "apps" {
  description = "Aplicativos do Dokploy. Cada um recebe o cliente app-<nome>."
  type        = list(string)
  default     = []
}

variable "caminho_retorno" {
  description = "Caminho fixo de retorno OIDC dos aplicativos (sem curinga)."
  type        = string
  default     = "/oauth2/callback"
}

variable "mfa" {
  type = object({
    metodos     = list(string)
    exigir_para = list(string)
  })
  default = { metodos = ["totp"], exigir_para = [] }
  validation {
    condition     = alltrue([for m in var.mfa.metodos : contains(["totp", "webauthn"], m)])
    error_message = "mfa.metodos aceita totp e webauthn."
  }
}

variable "provedores_idp" {
  description = "Provedores de nuvem por tipo (entra, google), vindos do tenant-base."
  type = map(object({
    tipo        = string
    tenant_id   = optional(string)
    segredo_ref = optional(string)
    ref         = optional(string)
  }))
  default = {}
}

variable "govbr_habilitar" {
  type    = bool
  default = false
}

variable "ldap" {
  description = "Federação com o diretório do tenant. null desliga."
  type = object({
    url            = string
    bind_dn        = string
    users_dn       = string
    groups_dn      = string
    usuario_rdn    = optional(string, "uid")
    usuario_uuid   = optional(string, "uid")
    object_classes = optional(list(string), ["posixAccount"])
    grupo_classes  = optional(list(string), ["posixGroup"])
    # Como o grupo lista os membros. posixGroup: memberUid com o uid (tipo UID).
    # groupOfNames, groupOfUniqueNames e grupos do AD: member ou uniqueMember com o DN (tipo DN).
    grupo_membro_atributo = optional(string, "memberUid")
    grupo_membro_tipo     = optional(string, "UID")
    nome_exibicao         = optional(string, "diretorio")
    sincronizar           = optional(bool, true)
  })
  default = null
}

variable "segredos" {
  description = <<-EOT
    Valores secretos por nome: ldap-bind, idp-entra, idp-google, idp-govbr.
    Nunca vão para tfvars nem para o Git. Entram por TF_VAR_segredos, SOPS ou cofre.
    Um provedor sem segredo informado é pulado e listado em idps_pendentes.
  EOT
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "sessao" {
  type = object({
    ociosa_minutos = optional(number, 30)
    maxima_horas   = optional(number, 8)
  })
  default = {}
}

variable "smtp_host" {
  type    = string
  default = null
}
