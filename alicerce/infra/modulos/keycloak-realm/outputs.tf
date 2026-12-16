output "realm_id" {
  value = keycloak_realm.tenant.id
}

output "clientes" {
  description = "client_id dos clientes OIDC criados."
  value       = sort(keys(keycloak_openid_client.cliente))
}

output "segredos_clientes" {
  description = "Segredos dos clientes, para o cofre do tenant (SOPS). Não imprimir."
  value       = { for k, c in keycloak_openid_client.cliente : k => c.client_secret }
  sensitive   = true
}

output "grupos" {
  value = sort(keys(keycloak_group.grupo))
}

output "idps_ativos" {
  value = sort(keys(local.idps_ativos))
}

output "idps_pendentes" {
  description = "Provedores do tenant sem segredo informado. Foram pulados."
  value       = local.idps_pendentes
}

output "mfa_ativo" {
  value = local.usa_mfa
}
