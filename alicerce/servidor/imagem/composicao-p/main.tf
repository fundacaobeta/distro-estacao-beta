# Composição do porte P sobre a imagem do servidor: papel Aplicação (Dokploy núcleo) e DNS com filtro (Blocky + Unbound).
# Raiz de laboratório: prova que os módulos do tenant sobem sobre o Docker/Swarm da imagem. Não é um tenant.
# Use por compor-p.sh. A identidade (Keycloak e Samba AD), o Workspace e a detecção ficam fora desta prova (ESTUDO.md).
terraform {
  required_version = ">= 1.9.0"
  backend "local" {}
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

variable "docker_host" {
  type    = string
  default = "tcp://127.0.0.1:2375"
}

variable "imagem_dokploy" {
  description = "Imagem do build Beta (núcleo Apache-2.0), por digest: nome@sha256:..."
  type        = string
}

provider "docker" {
  host = var.docker_host
}

resource "docker_network" "tenant" {
  name = "beta-servidor-tenant"
}

module "aplicacao" {
  source              = "../../../infra/modulos/aplicacao"
  prefixo             = "beta-servidor"
  rede                = docker_network.tenant.name
  dominio             = "beta.test"
  habilitar           = true
  imagem_dokploy      = var.imagem_dokploy
  exigir_digest       = true
  porta_registry_host = 5001
  # Sem Keycloak nesta prova: o oauth2-proxy não sobe e o painel fica sem acesso externo (comportamento do módulo).
  oidc = null
}

module "dns" {
  source              = "../../../infra/modulos/dns-filtro"
  prefixo             = "beta-servidor"
  rede                = docker_network.tenant.name
  dominios_bloqueados = ["bloqueado.beta.lab"]
  dados_locais        = { "permitido.beta.lab" = "192.0.2.10" }
  porta_host          = 5353
}

output "painel" {
  value = module.aplicacao.painel
}

output "registry" {
  value = module.aplicacao.registry
}

output "dns" {
  value = module.dns.endereco_dns
}
