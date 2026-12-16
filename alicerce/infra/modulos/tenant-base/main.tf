# Módulo sem recursos: normaliza o tenant e entrega nomes e listas derivados
# aos demais módulos. Nenhum provedor é necessário.

locals {
  t = var.tenant

  # Identificador curto e estável para nomes de recursos (contêineres, volumes).
  # Vem do IBGE quando há; senão, do slug do realm.
  id = local.t.ibge != null ? local.t.ibge : trimprefix(local.t.identidade.realm, "beta-")

  # Papéis padrão do contrato beta.identidade/v1, seção 3.5.
  grupos_beta = [
    "beta-servidor",
    "beta-gestor",
    "beta-ti",
    "beta-estagiario",
    "beta-admin-tenant",
    "beta-suporte",
    "beta-auditor",
  ]

  grupos_secretaria = { for slug, s in local.t.secretarias : slug => s.grupo }

  # Grupos org-* citados no tenant (exigência de MFA ou mapeamento).
  grupos_org = sort(distinct([
    for g in concat(
      local.t.identidade.mfa.exigir_para,
      keys(local.t.identidade.mapeamento_grupos)
    ) : g if startswith(g, "org-")
  ]))

  provedores_idp = {
    for p in local.t.identidade.aplicacao.provedores : p.tipo => p
    if p.tipo != "ldap"
  }

  usa_ldap = anytrue([for p in local.t.identidade.aplicacao.provedores : p.tipo == "ldap"])

  # Domínio de cada aplicativo do catálogo (Dokploy): <app>.<dominio do tenant>.
  hosts_apps = { for a in local.t.apps : a => "${a}.${local.t.dominio}" }
}
