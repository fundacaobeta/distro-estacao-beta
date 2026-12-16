output "espelho_oci" {
  description = "Endereço do espelho OCI dentro da rede do tenant. null se desligado."
  value       = var.habilitar.espelho ? "${var.prefixo}-espelho:5000" : null
}

output "espelho_container" {
  value = var.habilitar.espelho ? docker_container.espelho[0].name : null
}

output "espelho_volume" {
  description = "Volume do espelho, para o módulo backup."
  value       = var.habilitar.espelho ? docker_volume.espelho[0].name : null
}

output "arquivos_container" {
  value = var.habilitar.arquivos ? docker_container.arquivos[0].name : null
}

output "impressao_container" {
  value = var.habilitar.impressao ? docker_container.impressao[0].name : null
}

output "cotas_gb" {
  description = "Cota por pasta. Samba não aplica cota: ela é do sistema de arquivos (XFS/ZFS) do host [humano]."
  value       = { for p in local.pastas : p.nome => p.cota_gb }
}

output "dhcp_config" {
  description = "Opções de DHCP e boot por rede para o Ansible aplicar no DHCP do órgão."
  value       = local.dhcp_config
}
