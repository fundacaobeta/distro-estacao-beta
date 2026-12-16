# DNS em camadas (servidores/dns-e-filtragem, plano 1):
#   estação -> Blocky (filtro e política) -> Unbound (recursivo com DNSSEC e cache)
#   zonas internas -> DNS do diretório (condicional do Blocky)

locals {
  # Blocky lê listas de arquivo, URL ou texto em linha.
  denylists = merge(
    { for l in var.listas_bloqueio : l.nome => [l.url] },
    length(var.dominios_bloqueados) == 0 ? {} : {
      # A quebra de linha final faz o Blocky tratar o texto como lista em linha, não como caminho.
      tenant = ["${join("\n", var.dominios_bloqueados)}\n"]
    }
  )
  allowlists = length(var.dominios_permitidos) == 0 ? {} : {
    tenant = ["${join("\n", var.dominios_permitidos)}\n"]
  }

  blocky = merge(
    {
      upstreams = {
        groups  = { default = ["unbound:53"] }
        timeout = "3s"
      }
      bootstrapDns = [{ upstream = "tcp+udp:127.0.0.11:53" }]
      blocking = merge(
        {
          denylists = local.denylists
          clientGroupsBlock = {
            default = keys(local.denylists)
          }
          blockType = "zeroIp"
          loading = {
            # Falha de download de uma lista não derruba o resolvedor (link ruim, dns-e-filtragem R-offline).
            strategy = "fast"
          }
        },
        length(local.allowlists) == 0 ? {} : { allowlists = local.allowlists }
      )
      caching = {
        minTime           = "5m"
        maxTime           = "1h"
        prefetching       = true
        cacheTimeNegative = "30s"
      }
      ports = { dns = 53, http = 4000 }
      log   = { level = "info", format = "text" }
    },
    length(var.zonas_internas) == 0 ? {} : {
      conditional = { mapping = var.zonas_internas }
    }
  )

  unbound = templatefile("${path.module}/unbound.conf.tftpl", {
    dados_locais = var.dados_locais
    upstream_dot = var.upstream_dot
  })
}

resource "docker_image" "unbound" {
  name         = var.imagem_resolvedor
  keep_locally = true
}

resource "docker_image" "blocky" {
  name         = var.imagem_filtro
  keep_locally = true
}

resource "docker_container" "unbound" {
  name        = "${var.prefixo}-unbound"
  image       = docker_image.unbound.image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true
  command     = ["-d", "-c", "/etc/unbound/beta.conf"]

  networks_advanced {
    name    = var.rede
    aliases = ["unbound"]
  }

  upload {
    file    = "/etc/unbound/beta.conf"
    content = local.unbound
  }

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}

resource "docker_container" "blocky" {
  name        = "${var.prefixo}-blocky"
  image       = docker_image.blocky.image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true
  command     = ["--config", "/app/config.yml"]

  networks_advanced {
    name    = var.rede
    aliases = ["blocky", "dns"]
  }

  dynamic "ports" {
    for_each = var.porta_host == null ? [] : ["udp", "tcp"]
    content {
      internal = 53
      external = var.porta_host
      ip       = "127.0.0.1"
      protocol = ports.value
    }
  }

  upload {
    file    = "/app/config.yml"
    content = yamlencode(local.blocky)
  }

  # O resolvedor precisa existir antes do filtro iniciar.
  depends_on = [docker_container.unbound]

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}
