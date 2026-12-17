# Servidor de aplicação: Dokploy (núcleo Apache-2.0 compilado pela Beta), Postgres do painel, Traefik,
# registry local (rollback) e oauth2-proxy com Keycloak na frente do painel.
# Reproduz o que o install.sh oficial faz (lido em 12/2026): rede overlay, secrets, serviços Swarm
# `dokploy-postgres` e `dokploy`, e o contêiner `dokploy-traefik`. Os nomes `dokploy`, `dokploy-postgres`,
# `dokploy-network` e `dokploy-traefik` são o contrato do Dokploy e não levam o prefixo do tenant.
# Pré-requisito [humano]/playbook: o Docker do host já é um manager Swarm (`docker swarm init`). O provedor
# docker não inicia o Swarm. Prova: alicerce/servidor/poc/ESTUDO.md §8 e §12.

locals {
  proxy = var.habilitar && var.oidc != null
  rotulos_servico = merge(var.rotulos, {
    "br.beta.papel" = "aplicacao"
  })
  # O painel não publica porta no Swarm: o Swarm só publica em todas as interfaces (L6 proíbe).
  # O acesso é pelo oauth2-proxy (127.0.0.1) e pelo Traefik, que falam com o painel pela rede overlay.
  rede_overlay = "dokploy-network"
}

resource "random_password" "postgres" {
  count   = var.habilitar ? 1 : 0
  length  = 32
  special = false
}

resource "random_password" "auth" {
  count   = var.habilitar ? 1 : 0
  length  = 64
  special = false
}

# O oauth2-proxy exige um segredo de cookie de 16, 24 ou 32 bytes.
resource "random_password" "cookie" {
  count   = local.proxy ? 1 : 0
  length  = 32
  special = false
}

resource "docker_volume" "dados" {
  for_each = var.habilitar ? toset(["dokploy", "postgres", "registry"]) : toset([])
  name     = "${var.prefixo}-apps-${each.key}"
}

resource "docker_image" "postgres" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_postgres
  keep_locally = true
}

resource "docker_image" "dokploy" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_dokploy
  keep_locally = true
}

resource "docker_image" "traefik" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_traefik
  keep_locally = true
}

resource "docker_image" "registry" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_registry
  keep_locally = true
}

resource "docker_image" "oauth2_proxy" {
  count        = local.proxy ? 1 : 0
  name         = var.imagem_oauth2_proxy
  keep_locally = true
}

resource "docker_network" "dokploy" {
  count      = var.habilitar ? 1 : 0
  name       = local.rede_overlay
  driver     = "overlay"
  attachable = true
}

resource "docker_secret" "postgres" {
  count = var.habilitar ? 1 : 0
  name  = "dokploy_postgres_password"
  data  = base64encode(random_password.postgres[0].result)
}

resource "docker_secret" "auth" {
  count = var.habilitar ? 1 : 0
  name  = "dokploy_auth_secret"
  data  = base64encode(random_password.auth[0].result)
}

# Cria no host o diretório do Dokploy. O Swarm não cria a origem de um bind, e o Docker cria a de um
# contêiner. O contêiner nunca executa (`true`) e reaproveita a imagem do Postgres.
resource "docker_container" "preparo" {
  count    = var.habilitar ? 1 : 0
  name     = "${var.prefixo}-apps-preparo"
  image    = docker_image.postgres[0].image_id
  command  = ["true"]
  must_run = false
  restart  = "no"
  volumes {
    host_path      = var.dir_dokploy
    container_path = "/preparo/dokploy"
  }
  volumes {
    host_path      = "${var.dir_dokploy}/traefik"
    container_path = "/preparo/traefik"
  }
}

resource "docker_service" "postgres" {
  count = var.habilitar ? 1 : 0
  name  = "dokploy-postgres"

  task_spec {
    container_spec {
      image = var.imagem_postgres
      env = {
        POSTGRES_USER          = "dokploy"
        POSTGRES_DB            = "dokploy"
        POSTGRES_PASSWORD_FILE = "/run/secrets/postgres_password"
      }
      secrets {
        secret_id   = docker_secret.postgres[0].id
        secret_name = docker_secret.postgres[0].name
        file_name   = "/run/secrets/postgres_password"
      }
      mounts {
        type   = "volume"
        source = docker_volume.dados["postgres"].name
        target = "/var/lib/postgresql/data"
      }
    }
    placement {
      constraints = ["node.role==manager"]
    }
    networks_advanced {
      id = docker_network.dokploy[0].id
    }
  }

  mode {
    replicated {
      replicas = 1
    }
  }

  converge_config {
    delay   = "5s"
    timeout = "300s"
  }

  dynamic "labels" {
    for_each = local.rotulos_servico
    content {
      label = labels.key
      value = labels.value
    }
  }

  # O Swarm preenche as plataformas e fixa o digest da tag. Sem isto todo apply atualizaria o serviço.
  # A imagem do Postgres não muda por apply: trocar de versão exige pg_upgrade e backup (ESTUDO §7).
  lifecycle {
    ignore_changes = [
      task_spec[0].placement[0].platforms,
      task_spec[0].container_spec[0].image,
    ]
  }

  depends_on = [docker_image.postgres]
}

resource "docker_service" "dokploy" {
  count = var.habilitar ? 1 : 0
  name  = "dokploy"

  task_spec {
    container_spec {
      image = var.imagem_dokploy
      env = {
        RELEASE_TAG             = "latest"
        POSTGRES_PASSWORD_FILE  = "/run/secrets/postgres_password"
        BETTER_AUTH_SECRET_FILE = "/run/secrets/dokploy_auth_secret"
      }
      secrets {
        secret_id   = docker_secret.postgres[0].id
        secret_name = docker_secret.postgres[0].name
        file_name   = "/run/secrets/postgres_password"
      }
      secrets {
        secret_id   = docker_secret.auth[0].id
        secret_name = docker_secret.auth[0].name
        file_name   = "/run/secrets/dokploy_auth_secret"
      }
      mounts {
        type   = "bind"
        source = "/var/run/docker.sock"
        target = "/var/run/docker.sock"
      }
      # O Dokploy grava aqui o que o Traefik e os apps leem. O caminho é igual nos dois lados.
      mounts {
        type   = "bind"
        source = var.dir_dokploy
        target = var.dir_dokploy
      }
      mounts {
        type   = "volume"
        source = docker_volume.dados["dokploy"].name
        target = "/root/.docker"
      }
    }
    placement {
      constraints = ["node.role==manager"]
    }
    networks_advanced {
      id = docker_network.dokploy[0].id
    }
  }

  mode {
    replicated {
      replicas = 1
    }
  }

  update_config {
    parallelism = 1
    order       = "stop-first"
  }

  converge_config {
    delay   = "5s"
    timeout = "300s"
  }

  dynamic "labels" {
    for_each = local.rotulos_servico
    content {
      label = labels.key
      value = labels.value
    }
  }

  # O Swarm preenche as plataformas. A imagem muda por apply: é a atualização do Dokploy (T19).
  lifecycle {
    ignore_changes = [task_spec[0].placement[0].platforms]
  }

  depends_on = [docker_image.dokploy, docker_service.postgres, docker_container.preparo]
}

# O Traefik lê o traefik.yml que o Dokploy grava ao iniciar. Se o arquivo ainda não existe, o contêiner
# sai e o Docker o reinicia (restart always) até o arquivo aparecer.
resource "docker_container" "traefik" {
  count   = var.habilitar ? 1 : 0
  name    = "dokploy-traefik"
  image   = docker_image.traefik[0].image_id
  restart = "always"
  command = ["--configFile=${var.dir_dokploy}/traefik/traefik.yml"]
  networks_advanced {
    name = docker_network.dokploy[0].name
  }
  volumes {
    host_path      = "${var.dir_dokploy}/traefik"
    container_path = "${var.dir_dokploy}/traefik"
  }
  volumes {
    host_path      = "/var/run/docker.sock"
    container_path = "/var/run/docker.sock"
    read_only      = true
  }
  ports {
    internal = 80
    external = var.porta_http_host
    ip       = var.ip_publicacao
  }
  ports {
    internal = 443
    external = var.porta_https_host
    ip       = var.ip_publicacao
  }
  ports {
    internal = 443
    external = var.porta_https_host
    ip       = var.ip_publicacao
    protocol = "udp"
  }
  dynamic "labels" {
    for_each = local.rotulos_servico
    content {
      label = labels.key
      value = labels.value
    }
  }
  depends_on = [docker_service.dokploy]
}

# Registry local: o rollback do Dokploy só existe com `rollbackRegistryId` (ESTUDO §4). Só no loopback.
resource "docker_container" "registry" {
  count   = var.habilitar ? 1 : 0
  name    = "${var.prefixo}-apps-registry"
  image   = docker_image.registry[0].image_id
  restart = "unless-stopped"
  ports {
    internal = 5000
    external = var.porta_registry_host
    ip       = "127.0.0.1"
  }
  volumes {
    volume_name    = docker_volume.dados["registry"].name
    container_path = "/var/lib/registry"
  }
  dynamic "labels" {
    for_each = local.rotulos_servico
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# Login do painel pelo Keycloak. Nasce só com `oidc` definido. Só o grupo `oidc.grupo_permitido` passa.
resource "docker_container" "proxy" {
  count   = local.proxy ? 1 : 0
  name    = "${var.prefixo}-apps-proxy"
  image   = docker_image.oauth2_proxy[0].image_id
  restart = "unless-stopped"
  env = [
    "OAUTH2_PROXY_CLIENT_SECRET=${var.oidc_client_secret}",
    "OAUTH2_PROXY_COOKIE_SECRET=${random_password.cookie[0].result}",
  ]
  command = [
    "--provider=keycloak-oidc",
    "--oidc-issuer-url=${var.oidc.issuer_url}",
    "--client-id=${var.oidc.client_id}",
    "--code-challenge-method=S256",
    "--redirect-url=${var.oidc.url_publica}/oauth2/callback",
    "--scope=openid email profile",
    "--oidc-groups-claim=groups",
    "--allowed-group=${var.oidc.grupo_permitido}",
    "--email-domain=*",
    "--upstream=http://dokploy:3000",
    "--http-address=0.0.0.0:4180",
    "--reverse-proxy=true",
    "--skip-provider-button=true",
    "--cookie-secure=${startswith(var.oidc.url_publica, "https://")}",
    "--cookie-name=_beta_painel",
    "--cookie-expire=8h",
    "--cookie-refresh=1h",
    "--pass-user-headers=true",
    "--set-xauthrequest=true",
    "--silence-ping-logging=true",
    "--standard-logging=true",
    "--auth-logging=true",
    "--request-logging=true",
  ]
  networks_advanced {
    name = docker_network.dokploy[0].name
  }
  networks_advanced {
    name = var.rede
  }
  ports {
    internal = 4180
    external = var.porta_proxy_host
    ip       = "127.0.0.1"
  }
  dynamic "labels" {
    for_each = local.rotulos_servico
    content {
      label = labels.key
      value = labels.value
    }
  }
  depends_on = [docker_service.dokploy]
}
