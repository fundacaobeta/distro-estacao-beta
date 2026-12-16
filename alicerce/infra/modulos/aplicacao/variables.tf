variable "prefixo" {
  type = string
}

variable "rede" {
  type = string
}

variable "rotulos" {
  type    = map(string)
  default = {}
}

variable "habilitar" {
  description = "Liga o painel de aplicações. Desligado por padrão: exige Docker Swarm no host [humano]."
  type        = bool
  default     = false
}

variable "imagem_dokploy" {
  description = <<-EOT
    Imagem do Dokploy sem a pasta /proprietary (ADR servidores/edicoes-servidor-keycloak-dokploy).
    Sem valor padrão de propósito: o build Beta (ou a varredura que prove que a imagem oficial
    não distribui nem executa /proprietary) decide a referência.
  EOT
  type        = string
  validation {
    condition     = var.aceitar_imagem_upstream || !startswith(var.imagem_dokploy, "dokploy/dokploy")
    error_message = "a imagem oficial dokploy/dokploy inclui /proprietary. Use o build Beta ou defina aceitar_imagem_upstream = true depois da varredura (servidor-de-aplicacao, T1)."
  }
}

variable "aceitar_imagem_upstream" {
  type    = bool
  default = false
}

variable "imagem_postgres" {
  type    = string
  default = "postgres:16-alpine"
}

variable "imagem_redis" {
  type    = string
  default = "redis:7-alpine"
}

variable "dominio" {
  description = "Domínio do tenant. O painel responde em painel-apps.<dominio>, só pela rede interna."
  type        = string
}

variable "porta_painel_host" {
  description = "Porta no 127.0.0.1 do host. O painel nunca é publicado na internet (L6)."
  type        = number
  default     = 3000
}
