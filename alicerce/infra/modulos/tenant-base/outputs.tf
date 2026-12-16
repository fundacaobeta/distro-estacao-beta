output "id" {
  description = "Identificador curto do tenant, usado como prefixo de nomes."
  value       = local.id
}

output "prefixo" {
  description = "Prefixo de nomes de recursos: beta-<id>."
  value       = "beta-${local.id}"
}

output "realm" {
  value = local.t.identidade.realm
}

output "dominio" {
  value = local.t.dominio
}

output "porte" {
  value = local.t.porte
}

output "grupos_beta" {
  value = local.grupos_beta
}

output "grupos_secretaria" {
  description = "Mapa slug da secretaria para grupo sec-<slug>."
  value       = local.grupos_secretaria
}

output "grupos_org" {
  value = local.grupos_org
}

output "mfa" {
  value = {
    metodos     = local.t.identidade.mfa.aplicacao
    exigir_para = local.t.identidade.mfa.exigir_para
  }
}

output "provedores_idp" {
  description = "Provedores de nuvem (entra, google) por tipo."
  value       = local.provedores_idp
}

output "usa_ldap" {
  value = local.usa_ldap
}

output "govbr_habilitar" {
  value = local.t.identidade.aplicacao.govbr.habilitar
}

output "apps" {
  value = local.t.apps
}

output "hosts_apps" {
  value = local.hosts_apps
}

output "maquina" {
  value = local.t.identidade.maquina
}

output "servicos_base" {
  value = local.t.servicos_base
}

output "dns" {
  value = local.t.dns
}

output "backup" {
  value = local.t.backup
}

output "cloudflare" {
  value = local.t.cloudflare
}

output "rotulos" {
  description = "Rótulos Docker comuns a todos os recursos do tenant."
  value = {
    "br.beta.tenant" = local.id
    "br.beta.origem" = "alicerce/infra"
  }
}
