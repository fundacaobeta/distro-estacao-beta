# Prefeitura de exemplo (Betim, porte G) montada a partir de tenant.auto.tfvars.json.
# Aqui o servidor de domínio e o Keycloak já existem (VMs instaladas por Ansible); o OpenTofu
# configura o realm e sobe os serviços de base num nó Docker. Só validado, não aplicado [humano].

module "tenant" {
  source = "../../modulos/tenant-base"
  tenant = var.tenant
}

resource "docker_network" "tenant" {
  name   = module.tenant.prefixo
  driver = "bridge"
}

module "diretorio" {
  source       = "../../modulos/diretorio"
  prefixo      = module.tenant.prefixo
  modo         = "externo"
  maquina      = module.tenant.maquina
  porte        = module.tenant.porte
  ldap_externo = var.ldap_externo
  grupos = concat(
    module.tenant.grupos_beta,
    values(module.tenant.grupos_secretaria),
    module.tenant.grupos_org,
  )
}

module "realm" {
  source = "../../modulos/keycloak-realm"

  realm             = module.tenant.realm
  nome_exibicao     = var.tenant.orgao
  dominio           = module.tenant.dominio
  grupos_beta       = module.tenant.grupos_beta
  grupos_secretaria = module.tenant.grupos_secretaria
  grupos_org        = module.tenant.grupos_org
  apps              = module.tenant.apps
  mfa               = module.tenant.mfa
  provedores_idp    = module.tenant.provedores_idp
  govbr_habilitar   = module.tenant.govbr_habilitar
  ldap              = module.diretorio.ldap
  segredos          = var.segredos
}

module "servicos_base" {
  source        = "../../modulos/servicos-base"
  prefixo       = module.tenant.prefixo
  rede          = docker_network.tenant.name
  rotulos       = module.tenant.rotulos
  servicos_base = module.tenant.servicos_base
  habilitar     = { espelho = true, arquivos = true, impressao = true }
}

module "dns" {
  source              = "../../modulos/dns-filtro"
  prefixo             = module.tenant.prefixo
  rede                = docker_network.tenant.name
  rotulos             = module.tenant.rotulos
  listas_bloqueio     = module.tenant.dns.listas_bloqueio
  dominios_bloqueados = module.tenant.dns.dominios_bloqueados
  dominios_permitidos = module.tenant.dns.dominios_permitidos
  upstream_dot        = module.tenant.dns.upstream_dot
  # As zonas do diretório vão direto aos controladores de domínio (IP real [humano]).
  zonas_internas = { (module.tenant.maquina.dominio) = "10.0.0.10" }
  porta_host     = 53
}

module "backup" {
  source         = "../../modulos/backup"
  prefixo        = module.tenant.prefixo
  rede           = docker_network.tenant.name
  rotulos        = module.tenant.rotulos
  habilitar      = module.tenant.backup.habilitado
  volumes_origem = { for k, v in { espelho = module.servicos_base.espelho_volume } : k => v if v != null }
  destino        = module.tenant.backup.destino
  endpoint_s3    = "https://s3.betim-exemplo.mg.gov.br"
  retencao_dias  = module.tenant.backup.retencao_dias
  segredos       = var.segredos
}

module "aplicacao" {
  source         = "../../modulos/aplicacao"
  prefixo        = module.tenant.prefixo
  rede           = docker_network.tenant.name
  dominio        = module.tenant.dominio
  habilitar      = length(module.tenant.apps) > 0
  imagem_dokploy = var.imagem_dokploy
}

# O Workspace é opcional e nasce desligado (BETA Workspace, R1).
module "workspace" {
  source  = "../../modulos/workspace"
  prefixo = module.tenant.prefixo
  rede    = docker_network.tenant.name
}
