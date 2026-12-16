variable "prefixo" {
  type = string
}

variable "rede" {
  description = "Nome da rede Docker onde o contêiner entra (modo conteiner-teste)."
  type        = string
  default     = null
}

variable "rotulos" {
  type    = map(string)
  default = {}
}

variable "modo" {
  description = <<-EOT
    conteiner-teste: sobe um LDAP de teste (GLAuth) em contêiner. Só laboratório.
    externo: o diretório já existe (UCS, Samba AD, FreeIPA, AD). O módulo só valida
    e entrega o contrato de ligação (ldap) e a especificação da VM (vm_spec).
  EOT
  type        = string
  default     = "externo"
  validation {
    condition     = contains(["conteiner-teste", "externo"], var.modo)
    error_message = "modo deve ser conteiner-teste ou externo."
  }
}

variable "maquina" {
  description = "Bloco identidade.maquina do tenant."
  type = object({
    provedor       = string
    dominio        = string
    kerberos_realm = string
    login_nuvem    = optional(string, "nenhum")
    replicas       = optional(number, 1)
  })
}

variable "grupos" {
  description = "Grupos beta-*, sec-* e org-* que o diretório deve conter."
  type        = list(string)
  default     = []
}

variable "porta_host" {
  description = "Porta no 127.0.0.1 do host para o LDAP de teste. null não publica."
  type        = number
  default     = null
}

variable "imagem" {
  type    = string
  default = "ghcr.io/glauth/glauth:v2.4.0"
}

variable "ldap_externo" {
  description = "Dados de ligação quando modo = externo."
  type = object({
    url       = string
    bind_dn   = string
    users_dn  = string
    groups_dn = string
    # AD e UCS: grupos com member/uniqueMember (tipo DN). posixGroup: memberUid (tipo UID).
    grupo_classes         = optional(list(string), ["posixGroup"])
    grupo_membro_atributo = optional(string, "memberUid")
    grupo_membro_tipo     = optional(string, "UID")
  })
  default = null
}

variable "porte" {
  type    = string
  default = "P"
}
