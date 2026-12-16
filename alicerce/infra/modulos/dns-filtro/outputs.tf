output "filtro" {
  value = docker_container.blocky.name
}

output "resolvedor" {
  value = docker_container.unbound.name
}

output "endereco_dns" {
  description = "Nome do filtro na rede Docker do tenant (resolvedor A)."
  value       = "dns"
}

output "porta_host" {
  value = var.porta_host
}
