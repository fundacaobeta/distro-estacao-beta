# BETA Workspace (servidores/beta-workspace): esqueleto opcional.
# Candidatos da spec: Stalwart (e-mail), Nextcloud (arquivos, agenda, Talk), Jitsi (vídeo).
# O módulo só garante o contrato: liga/desliga por serviço, imagem fixada, rede do tenant e
# rótulos. Configuração fina (OIDC no Keycloak, SPF/DKIM/DMARC, MTA-STS) é do plano da spec
# e fica para a implementação do serviço [humano].

locals {
  ativos = { for k, s in var.servicos : k => s if s.habilitar }
}

resource "docker_image" "servico" {
  for_each     = local.ativos
  name         = each.value.imagem
  keep_locally = true
}

resource "docker_volume" "dados" {
  for_each = local.ativos
  name     = "${var.prefixo}-workspace-${each.key}"
}

resource "docker_container" "servico" {
  for_each    = local.ativos
  name        = "${var.prefixo}-workspace-${each.key}"
  image       = docker_image.servico[each.key].image_id
  restart     = "unless-stopped"
  memory      = each.value.memoria_mb
  memory_swap = 2 * each.value.memoria_mb
  env         = [for k, v in each.value.env : "${k}=${v}"]

  networks_advanced {
    name    = var.rede
    aliases = [each.key]
  }

  volumes {
    volume_name    = docker_volume.dados[each.key].name
    container_path = "/data"
  }

  dynamic "labels" {
    for_each = merge(var.rotulos, { "br.beta.workspace" = each.key })
    content {
      label = labels.key
      value = labels.value
    }
  }
}
