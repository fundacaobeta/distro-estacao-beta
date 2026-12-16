output "servicos_ativos" {
  value = sort(keys(local.ativos))
}

output "containers" {
  value = { for k, c in docker_container.servico : k => c.name }
}
