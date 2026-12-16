terraform {
  required_version = ">= 1.9.0"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
    keycloak = {
      source  = "keycloak/keycloak"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
  # Estado local. A cifra é ligada por TF_ENCRYPTION (ver lab.sh), sem segredo no código.
  backend "local" {
    path = ".estado/terraform.tfstate"
  }
}

provider "docker" {
  host = var.docker_host
}

# O servidor Keycloak nasce no mesmo apply. Por isso o login é adiado (initial_login = false)
# e o módulo do servidor só termina quando o healthcheck passa (wait = true).
provider "keycloak" {
  url           = var.keycloak_url_admin
  client_id     = "admin-cli"
  username      = "admin"
  password      = var.senha_admin
  initial_login = false
  base_path     = ""
}
