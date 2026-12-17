output "painel" {
  description = "Endereço do painel pelo oauth2-proxy, só no loopback do host. null se desligado ou sem oidc."
  value       = var.habilitar && var.oidc != null ? "http://127.0.0.1:${var.porta_proxy_host}" : null
}

output "host_painel" {
  value = "painel-apps.${var.dominio}"
}

output "registry" {
  description = "Endereço do registry local, para cadastrar no Dokploy (rollbackRegistry). null se desligado."
  value       = var.habilitar ? "localhost:${var.porta_registry_host}" : null
}

output "rede_dokploy" {
  value = var.habilitar ? "dokploy-network" : null
}
