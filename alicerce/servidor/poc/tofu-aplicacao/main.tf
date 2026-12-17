# Raiz de laboratório que aplica o módulo alicerce/infra/modulos/aplicacao num Docker (dind) com Swarm.
# Não é um tenant: serve só para provar o módulo (ESTUDO §12). Use pelo script aplicar-modulo.sh.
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
  description = "Imagem do build Beta, por digest (nome@sha256:...)."
  type        = string
}

variable "oidc_client_secret" {
  type      = string
  sensitive = true
}

provider "docker" {
  host = var.docker_host
}

module "aplicacao" {
  source              = "../../../infra/modulos/aplicacao"
  prefixo             = "beta-lab"
  rede                = "beta-dokploy-lab"
  dominio             = "beta.test"
  habilitar           = true
  imagem_dokploy      = var.imagem_dokploy
  exigir_digest       = true
  porta_registry_host = 5001
  oidc = {
    issuer_url  = "http://beta-dokploy-keycloak:8080/realms/beta"
    url_publica = "http://beta-lab-apps-proxy:4180"
  }
  oidc_client_secret = var.oidc_client_secret
}

output "painel" {
  value = module.aplicacao.painel
}

output "registry" {
  value = module.aplicacao.registry
}
