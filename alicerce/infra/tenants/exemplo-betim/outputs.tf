output "realm" {
  value = module.realm.realm_id
}

output "vm_servidor_de_dominio" {
  description = "Especificação da VM do servidor de domínio para o provedor de VMs do tenant."
  value       = module.diretorio.vm_spec
}

output "idps_pendentes" {
  value = module.realm.idps_pendentes
}

output "dhcp_config" {
  value = module.servicos_base.dhcp_config
}
