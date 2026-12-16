output "realm" {
  value = module.realm.realm_id
}

output "clientes" {
  value = module.realm.clientes
}

output "grupos" {
  value = module.realm.grupos
}

output "idps_pendentes" {
  value = module.realm.idps_pendentes
}

output "containers" {
  value = {
    keycloak = module.keycloak_servidor.container
    ldap     = module.diretorio.container
    filtro   = module.dns.filtro
    unbound  = module.dns.resolvedor
    espelho  = module.servicos_base.espelho_container
    backup   = module.backup.container
  }
}

output "volume_repo_backup" {
  value = module.backup.volume_repo
}

output "senha_usuarios_teste" {
  description = "Senhas dos usuários de teste do LDAP. Só laboratório."
  value       = module.diretorio.senhas_usuarios_teste
  sensitive   = true
}
