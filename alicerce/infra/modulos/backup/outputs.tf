output "container" {
  value = var.habilitar ? docker_container.restic[0].name : null
}

output "repositorio" {
  value = var.habilitar ? local.repo : null
}

output "senha_restic" {
  description = "Senha do repositório. Guardar fora do servidor (SOPS e cópia em papel)."
  value       = var.habilitar ? random_password.restic[0].result : null
  sensitive   = true
}

output "volume_repo" {
  value = var.habilitar && !local.s3 ? docker_volume.repo[0].name : null
}
