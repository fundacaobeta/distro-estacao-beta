# Backup 3-2-1 com restic (servicos-de-base R6 e R7).
# Este módulo entrega uma cópia cifrada. A cópia imutável (portes M e G) e a guarda da
# senha fora do servidor são do operador [humano].

locals {
  s3      = startswith(var.destino, "s3://")
  repo    = local.s3 ? "s3:${coalesce(var.endpoint_s3, "")}/${trimprefix(var.destino, "s3://")}" : "/repo"
  dias    = var.retencao_dias
  roteiro = <<-EOT
    set -eu
    restic cat config >/dev/null 2>&1 || restic init
    while true; do
      restic backup /dados --tag beta --host ${var.prefixo}
      restic forget --keep-within ${local.dias}d --prune
      restic check
      sleep ${var.intervalo_segundos}
    done
  EOT
}

resource "random_password" "restic" {
  count   = var.habilitar ? 1 : 0
  length  = 32
  special = false
}

resource "docker_image" "restic" {
  count        = var.habilitar ? 1 : 0
  name         = var.imagem
  keep_locally = true
}

resource "docker_volume" "repo" {
  count = var.habilitar && !local.s3 ? 1 : 0
  name  = "${var.prefixo}-backup-repo"
}

resource "docker_container" "restic" {
  count       = var.habilitar ? 1 : 0
  name        = "${var.prefixo}-backup"
  image       = docker_image.restic[0].image_id
  restart     = "unless-stopped"
  memory      = var.memoria_mb
  memory_swap = 2 * var.memoria_mb
  must_run    = true

  entrypoint = ["/bin/sh", "-c"]
  command    = [local.roteiro]

  env = concat(
    [
      "RESTIC_REPOSITORY=${local.repo}",
      "RESTIC_PASSWORD=${random_password.restic[0].result}",
    ],
    local.s3 ? [
      "AWS_ACCESS_KEY_ID=${lookup(var.segredos, "aws-access-key", "")}",
      "AWS_SECRET_ACCESS_KEY=${lookup(var.segredos, "aws-secret-key", "")}",
    ] : []
  )

  networks_advanced {
    name = var.rede
  }

  dynamic "volumes" {
    for_each = local.s3 ? [] : [1]
    content {
      volume_name    = docker_volume.repo[0].name
      container_path = "/repo"
    }
  }

  dynamic "volumes" {
    for_each = var.volumes_origem
    content {
      volume_name    = volumes.value
      container_path = "/dados/${volumes.key}"
      read_only      = true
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
