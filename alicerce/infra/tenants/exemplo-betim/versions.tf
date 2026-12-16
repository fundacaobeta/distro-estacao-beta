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

  # Estado sem serviço pago. Escolha UM backend por tenant e cifre o estado (ver README.md):
  #   local  : arquivo no disco do runner da CI, com cifra de estado do OpenTofu (TF_ENCRYPTION);
  #   s3     : S3 compatível (MinIO, Garage, Ceph) com `-backend-config` para endpoint e chaves;
  #   http   : servidor de estado próprio (por exemplo o GitLab/Forgejo do tenant).
  # O bloco abaixo é o mais simples e vale para o runner do próprio tenant.
  backend "local" {
    path = "estado/terraform.tfstate"
  }
}

provider "docker" {
  # Nó único de serviços do tenant. Em produção: ssh://beta-infra@servicos.<dominio>.
  host = var.docker_host
}

provider "keycloak" {
  url       = var.keycloak_url
  client_id = "admin-cli"
  username  = var.keycloak_admin_usuario
  password  = var.keycloak_admin_senha
}
