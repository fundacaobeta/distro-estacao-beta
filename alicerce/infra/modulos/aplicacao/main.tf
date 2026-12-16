# Servidor de aplicação: Dokploy (núcleo Apache-2.0) com Postgres e Redis.
# Esqueleto: o Dokploy gerencia um Swarm e precisa do socket do Docker do host. Só foi
# testado com provedor simulado (tofu test). A instalação real é prova de conceito [humano].

resource "random_password" "postgres" {
  count   = var.habilitar ? 1 : 0
  length  = 32
  special = false
}

resource "docker_volume" "dados" {
  for_each = var.habilitar ? toset(["dokploy", "postgres", "redis"]) : toset([])
  name     = "${var.prefixo}-apps-${each.key}"
}

resource "docker_image" "postgres" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_postgres
  keep_locally = true
}

resource "docker_image" "redis" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_redis
  keep_locally = true
}

resource "docker_image" "dokploy" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem_dokploy
  keep_locally = true
}

resource "docker_container" "postgres" {
  count   = var.habilitar ? 1 : 0
  name    = "${var.prefixo}-apps-postgres"
  image   = docker_image.postgres[0].image_id
  restart = "unless-stopped"
  env = [
    "POSTGRES_USER=dokploy",
    "POSTGRES_DB=dokploy",
    "POSTGRES_PASSWORD=${random_password.postgres[0].result}",
  ]
  networks_advanced {
    name    = var.rede
    aliases = ["apps-postgres"]
  }
  volumes {
    volume_name    = docker_volume.dados["postgres"].name
    container_path = "/var/lib/postgresql/data"
  }
}

resource "docker_container" "redis" {
  count   = var.habilitar ? 1 : 0
  name    = "${var.prefixo}-apps-redis"
  image   = docker_image.redis[0].image_id
  restart = "unless-stopped"
  networks_advanced {
    name    = var.rede
    aliases = ["apps-redis"]
  }
  volumes {
    volume_name    = docker_volume.dados["redis"].name
    container_path = "/data"
  }
}

resource "docker_container" "dokploy" {
  count   = var.habilitar ? 1 : 0
  name    = "${var.prefixo}-apps-dokploy"
  image   = docker_image.dokploy[0].image_id
  restart = "unless-stopped"
  env = [
    "DATABASE_URL=postgresql://dokploy:${random_password.postgres[0].result}@apps-postgres:5432/dokploy",
    "REDIS_URL=redis://apps-redis:6379",
    "PORT=3000",
  ]
  networks_advanced {
    name = var.rede
  }
  ports {
    internal = 3000
    external = var.porta_painel_host
    ip       = "127.0.0.1"
  }
  volumes {
    volume_name    = docker_volume.dados["dokploy"].name
    container_path = "/etc/dokploy"
  }
  volumes {
    host_path      = "/var/run/docker.sock"
    container_path = "/var/run/docker.sock"
  }
  depends_on = [docker_container.postgres, docker_container.redis]

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}
