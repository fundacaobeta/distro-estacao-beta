# Prefeitura de laboratório em contêineres Docker locais (servicos-de-base CA7: um comando só).
# Sobe: Keycloak com o realm do tenant, LDAP de teste, Blocky + Unbound, espelho OCI (Zot) e backup (restic).

module "tenant" {
  source = "../../modulos/tenant-base"
  tenant = var.tenant
}

resource "docker_network" "tenant" {
  name   = module.tenant.prefixo
  driver = "bridge"
  labels {
    label = "br.beta.tenant"
    value = module.tenant.id
  }
}

locals {
  rede              = docker_network.tenant.name
  mapeamento_grupos = try(var.tenant.identidade.mapeamento_grupos, {})
}

module "diretorio" {
  source  = "../../modulos/diretorio"
  prefixo = module.tenant.prefixo
  rede    = local.rede
  rotulos = module.tenant.rotulos
  modo    = "conteiner-teste"
  maquina = module.tenant.maquina
  porte   = module.tenant.porte
  grupos = concat(
    module.tenant.grupos_beta,
    values(module.tenant.grupos_secretaria),
    module.tenant.grupos_org,
    # Grupos nativos do órgão (mapeamento_grupos): existem só no diretório.
    flatten(values(local.mapeamento_grupos)),
  )
}

module "keycloak_servidor" {
  source      = "../../modulos/keycloak-servidor"
  prefixo     = module.tenant.prefixo
  rede        = local.rede
  rotulos     = module.tenant.rotulos
  admin_senha = var.senha_admin
  porta_host  = var.portas.keycloak
}

module "realm" {
  source = "../../modulos/keycloak-realm"

  realm             = module.tenant.realm
  nome_exibicao     = "Laboratório ${var.tenant.orgao}"
  dominio           = module.tenant.dominio
  grupos_beta       = module.tenant.grupos_beta
  grupos_secretaria = module.tenant.grupos_secretaria
  grupos_org        = module.tenant.grupos_org
  apps              = module.tenant.apps
  mfa               = module.tenant.mfa
  mapeamento_grupos = local.mapeamento_grupos
  provedores_idp    = module.tenant.provedores_idp
  govbr_habilitar   = module.tenant.govbr_habilitar
  ldap              = module.diretorio.ldap

  # Sem segredos de Entra, Google e gov.br no laboratório: os provedores ficam em idps_pendentes.
  segredos = { "ldap-bind" = module.diretorio.senha_bind }

  depends_on = [module.keycloak_servidor]
}

module "servicos_base" {
  source             = "../../modulos/servicos-base"
  prefixo            = module.tenant.prefixo
  rede               = local.rede
  rotulos            = module.tenant.rotulos
  servicos_base      = module.tenant.servicos_base
  porta_espelho_host = var.portas.registro
}

module "dns" {
  source              = "../../modulos/dns-filtro"
  prefixo             = module.tenant.prefixo
  rede                = local.rede
  rotulos             = module.tenant.rotulos
  dominios_bloqueados = module.tenant.dns.dominios_bloqueados
  dominios_permitidos = module.tenant.dns.dominios_permitidos
  listas_bloqueio     = module.tenant.dns.listas_bloqueio
  # Registro de teste, para provar a resolução sem depender da internet.
  dados_locais = { "permitido.teste.beta" = "10.20.30.40" }
  porta_host   = var.portas.dns
}

module "backup" {
  source             = "../../modulos/backup"
  prefixo            = module.tenant.prefixo
  rede               = local.rede
  rotulos            = module.tenant.rotulos
  volumes_origem     = { espelho = module.servicos_base.espelho_volume }
  retencao_dias      = module.tenant.backup.retencao_dias
  intervalo_segundos = 120
}
