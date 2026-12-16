# Serviços de base da edição servidor (servidores/servicos-de-base).
#
# Provisionado aqui como contêiner: espelho OCI (Zot), arquivos (Samba) e impressão (CUPS).
# Só o Zot foi aplicado em laboratório. Samba e CUPS são validados e testados com provedor
# simulado; a prova de CA1 e CA2 exige máquina real [humano].
# DHCP e implantação por rede dependem de camada 2 do órgão e saem como configuração
# renderizada (output dhcp_config) para o Ansible, não como contêiner.

locals {
  zot_config = {
    distSpecVersion = "1.1.0"
    storage = {
      rootDirectory = "/var/lib/registry"
      gc            = true
      dedupe        = true
    }
    http = { address = "0.0.0.0", port = "5000" }
    log  = { level = "info" }
  }

  pastas       = var.servicos_base.arquivos.pastas
  grupos_samba = { for i, g in sort(distinct([for p in local.pastas : p.grupo])) : g => 10000 + i }

  # Opções de boot por rede para o DHCP do órgão (modo proxy ou substituição).
  dhcp_config = {
    modo          = var.servicos_base.dhcp.modo
    manifesto_url = var.servicos_base.implantacao.manifesto_url
    espelho_oci   = var.habilitar.espelho ? "http://${var.prefixo}-espelho:5000" : null
  }
}

# ------------------------------------------------------------------ Espelho OCI (R5)

resource "docker_image" "espelho" {
  count        = var.habilitar.espelho ? 1 : 0
  name         = var.imagens.espelho
  keep_locally = true
}

resource "docker_volume" "espelho" {
  count = var.habilitar.espelho ? 1 : 0
  name  = "${var.prefixo}-espelho"
}

resource "docker_container" "espelho" {
  count       = var.habilitar.espelho ? 1 : 0
  name        = "${var.prefixo}-espelho"
  image       = docker_image.espelho[0].image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true

  command = ["serve", "/etc/zot/config.json"]

  networks_advanced {
    name    = var.rede
    aliases = ["espelho", "registro"]
  }

  dynamic "ports" {
    for_each = var.porta_espelho_host == null ? [] : [1]
    content {
      internal = 5000
      external = var.porta_espelho_host
      ip       = "127.0.0.1"
    }
  }

  volumes {
    volume_name    = docker_volume.espelho[0].name
    container_path = "/var/lib/registry"
  }

  upload {
    file    = "/etc/zot/config.json"
    content = jsonencode(local.zot_config)
  }

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# ------------------------------------------------------------------ Arquivos (R1)

resource "docker_image" "arquivos" {
  count        = var.habilitar.arquivos ? 1 : 0
  name         = var.imagens.arquivos
  keep_locally = true
}

resource "docker_volume" "pasta" {
  for_each = var.habilitar.arquivos ? { for p in local.pastas : p.nome => p } : {}
  name     = "${var.prefixo}-pasta-${each.key}"
}

resource "docker_container" "arquivos" {
  count       = var.habilitar.arquivos ? 1 : 0
  name        = "${var.prefixo}-arquivos"
  image       = docker_image.arquivos[0].image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true

  networks_advanced {
    name    = var.rede
    aliases = ["arquivos"]
  }

  # O acesso por grupo do diretório (Kerberos/SSSD) é feito ao ingressar no domínio [humano].
  # Aqui as pastas ficam restritas ao grupo local de mesmo nome.
  env = concat(
    ["NOMETAG=beta"],
    [for g, gid in local.grupos_samba : "GROUP_${g}=${gid}"],
    [for p in local.pastas :
      "SAMBA_VOLUME_CONFIG_${replace(p.nome, "-", "_")}=[${p.nome}]; path=/shares/${p.nome}; valid users = @${p.grupo}; read only = no; vfs objects = shadow_copy2"
    ]
  )

  dynamic "volumes" {
    for_each = docker_volume.pasta
    content {
      volume_name    = volumes.value.name
      container_path = "/shares/${volumes.key}"
    }
  }

  dynamic "labels" {
    for_each = var.rotulos
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# ------------------------------------------------------------------ Impressão (R2)

resource "docker_image" "impressao" {
  count        = var.habilitar.impressao ? 1 : 0
  name         = var.imagens.impressao
  keep_locally = true
}

resource "docker_container" "impressao" {
  count       = var.habilitar.impressao ? 1 : 0
  name        = "${var.prefixo}-impressao"
  image       = docker_image.impressao[0].image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true

  networks_advanced {
    name    = var.rede
    aliases = ["impressao"]
  }

  dynamic "labels" {
    for_each = merge(var.rotulos, {
      "br.beta.filas" = join(",", [for f in var.servicos_base.impressao.filas : f.nome])
    })
    content {
      label = labels.key
      value = labels.value
    }
  }
}
