output "ldap" {
  description = "Contrato de ligação do Keycloak ao diretório. null se não houver."
  value       = local.teste ? local.ldap_teste : local.ldap_externo
}

output "senha_bind" {
  description = "Senha da conta de leitura (só modo de teste)."
  value       = local.teste ? random_password.bind[0].result : null
  sensitive   = true
}

output "senhas_usuarios_teste" {
  value     = { for u, p in random_password.usuario : u => p.result }
  sensitive = true
}

output "usuarios_teste" {
  value = local.teste ? keys(local.usuarios_teste) : []
}

output "base_dn" {
  value = local.base_dn
}

output "container" {
  value = local.teste ? docker_container.ldap[0].name : null
}

output "vm_spec" {
  description = "Especificação da VM do servidor de domínio para o provedor de VMs do tenant (libvirt ou Proxmox). Não cria nada."
  value = var.modo == "externo" ? {
    provedor       = var.maquina.provedor
    dominio        = var.maquina.dominio
    kerberos_realm = var.maquina.kerberos_realm
    instancias     = var.maquina.replicas
    recursos       = local.vm_por_porte[var.porte]
    grupos         = sort(tolist(local.grupos))
  } : null
}
