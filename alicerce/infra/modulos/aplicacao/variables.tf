variable "prefixo" {
  type = string
}

variable "rede" {
  description = "Rede Docker do tenant, onde está o Keycloak. O oauth2-proxy entra nela e na rede overlay do Dokploy."
  type        = string
}

variable "rotulos" {
  type    = map(string)
  default = {}
}

variable "habilitar" {
  description = "Liga o painel de aplicações. Desligado por padrão: exige o Docker do host em modo Swarm (manager) [humano]."
  type        = bool
  default     = false
}

variable "imagem_dokploy" {
  description = <<-EOT
    Imagem do Dokploy compilada pela Beta, sem /proprietary (ADR servidores/dokploy-nucleo-compilado-pela-beta).
    Em produção use a referência por digest (`registro/beta/dokploy-nucleo@sha256:...`) com `exigir_digest = true`.
    Sem valor padrão de propósito: a imagem oficial `dokploy/dokploy` distribui o código DSAL e é recusada.
  EOT
  type        = string
  validation {
    condition     = var.aceitar_imagem_upstream || !can(regex("(^|/)dokploy/dokploy([:@]|$)", var.imagem_dokploy))
    error_message = "a imagem oficial dokploy/dokploy inclui /proprietary (ESTUDO §3.1). Use o build Beta ou defina aceitar_imagem_upstream = true depois da varredura (servidor-de-aplicacao, T1)."
  }
  validation {
    condition     = !var.exigir_digest || can(regex("@sha256:[0-9a-f]{64}$", var.imagem_dokploy))
    error_message = "exigir_digest = true pede a imagem por digest: nome@sha256:<64 hexadecimais>."
  }
}

variable "exigir_digest" {
  description = "Recusa imagem por tag. Ligar em produção. O padrão é falso só porque o laboratório e o tenant de exemplo usam tag."
  type        = bool
  default     = false
}

variable "aceitar_imagem_upstream" {
  type    = bool
  default = false
}

variable "imagem_postgres" {
  type    = string
  default = "postgres:16"
}

variable "imagem_traefik" {
  type    = string
  default = "traefik:v3.8.0"
}

variable "imagem_registry" {
  description = "Registry local (Apache-2.0), exigido pelo rollback do Dokploy."
  type        = string
  default     = "registry:2"
}

variable "imagem_oauth2_proxy" {
  description = "oauth2-proxy (MIT)."
  type        = string
  default     = "quay.io/oauth2-proxy/oauth2-proxy:v7.15.6"
}

variable "dominio" {
  description = "Domínio do tenant. O painel responde em painel-apps.<dominio>, só pela rede interna."
  type        = string
}

variable "dir_dokploy" {
  description = "Diretório do Dokploy no host. O Dokploy, o Traefik e os apps o enxergam pelo mesmo caminho."
  type        = string
  default     = "/etc/dokploy"
}

variable "ip_publicacao" {
  description = "Endereço em que o Traefik publica 80 e 443."
  type        = string
  default     = "0.0.0.0"
}

variable "porta_http_host" {
  type    = number
  default = 80
}

variable "porta_https_host" {
  type    = number
  default = 443
}

variable "porta_registry_host" {
  description = "Porta do registry local no 127.0.0.1 do host. É o endereço `localhost:<porta>` que se cadastra no Dokploy."
  type        = number
  default     = 5000
}

variable "porta_proxy_host" {
  description = "Porta do oauth2-proxy no 127.0.0.1 do host. O painel nunca é publicado na internet (L6)."
  type        = number
  default     = 4180
}

variable "oidc" {
  description = <<-EOT
    Cliente OIDC do oauth2-proxy no Keycloak (contrato de identidade/servidor-de-identidade). Com `null` o
    proxy não sobe e o painel fica sem acesso externo (o Swarm não publica porta no loopback).
    `grupo_permitido` não pode ser vazio: vazio liberaria todo usuário do realm.
    `url_publica` é o endereço que o navegador usa (https em produção). O segredo vai em `oidc_client_secret`.
  EOT
  type = object({
    issuer_url      = string
    client_id       = optional(string, "painel-apps")
    grupo_permitido = optional(string, "beta-ti")
    url_publica     = string
  })
  default = null
  validation {
    condition     = var.oidc == null || length(trimspace(var.oidc.grupo_permitido)) > 0
    error_message = "oidc.grupo_permitido não pode ser vazio."
  }
  validation {
    condition     = var.oidc == null || var.oidc_client_secret != null
    error_message = "oidc exige oidc_client_secret."
  }
}

variable "oidc_client_secret" {
  description = "Segredo do cliente OIDC do oauth2-proxy. Vem do cofre (sops://), nunca literal."
  type        = string
  default     = null
  sensitive   = true
}
