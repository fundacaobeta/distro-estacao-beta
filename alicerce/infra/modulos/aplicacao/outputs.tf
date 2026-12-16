output "painel" {
  description = "Endereço local do painel. null se desligado."
  value       = var.habilitar ? "http://127.0.0.1:${var.porta_painel_host}" : null
}

output "host_painel" {
  value = "painel-apps.${var.dominio}"
}
