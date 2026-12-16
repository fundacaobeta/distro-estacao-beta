output "container" {
  value = docker_container.keycloak.name
}

output "url_interna" {
  description = "URL dentro da rede do tenant."
  value       = "http://keycloak:8080"
}
