# Realm por tenant conforme beta.identidade/v1 (docs/specs/identidade/servidor-de-identidade, seção 3).

locals {
  # Chaves de segredos presentes. As chaves não são secretas; os valores são.
  segredos_presentes = nonsensitive(toset(keys(var.segredos)))

  grupos_todos = toset(concat(
    var.grupos_beta,
    values(var.grupos_secretaria),
    var.grupos_org,
  ))

  # Clientes OIDC padrão (3.1) mais um por aplicativo.
  clientes = merge(
    {
      "beta-portal"  = { nome = "Portal Beta", host = "portal" }
      "beta-painel"  = { nome = "Painel de configuração", host = "painel" }
      "beta-control" = { nome = "BETA Control (UEM)", host = "control" }
    },
    { for a in var.apps : "app-${a}" => { nome = a, host = a } }
  )

  exigir_mfa = toset(var.mfa.exigir_para)
  usa_mfa    = length(local.exigir_mfa) > 0

  # mapeamento_grupos: grupo nativo -> papéis Beta. Só papéis de grupos_beta viram papel;
  # chave org-* não é papel e só herda o papel de MFA.
  nativos = toset(flatten(values(var.mapeamento_grupos)))
  papeis_nativo = {
    for n in local.nativos : n => sort([
      for beta, ns in var.mapeamento_grupos : beta
      if contains(ns, n) && contains(var.grupos_beta, beta)
    ])
  }
  mfa_nativo = {
    for n in local.nativos : n => local.usa_mfa && anytrue([
      for beta, ns in var.mapeamento_grupos : contains(ns, n) && contains(local.exigir_mfa, beta)
    ])
  }

  idps_ativos = {
    for k, p in var.provedores_idp : k => p
    if contains(local.segredos_presentes, "idp-${k}")
  }
  idps_pendentes = sort([
    for k, p in var.provedores_idp : k
    if !contains(local.segredos_presentes, "idp-${k}")
  ])
}

resource "keycloak_realm" "tenant" {
  realm        = var.realm
  enabled      = true
  display_name = coalesce(var.nome_exibicao, var.realm)

  # Sem cadastro aberto e sem senha esquecida por e-mail sem SMTP.
  registration_allowed     = false
  login_with_email_allowed = true
  duplicate_emails_allowed = false
  reset_password_allowed   = var.smtp_host != null
  verify_email             = var.smtp_host != null
  ssl_required             = "external"

  sso_session_idle_timeout = "${var.sessao.ociosa_minutos}m"
  sso_session_max_lifespan = "${var.sessao.maxima_horas}h"

  password_policy = "length(12) and notUsername"

  # Eventos de login e de administração ligados (3.1).
  security_defenses {
    brute_force_detection {
      permanent_lockout                = false
      max_login_failures               = 10
      failure_reset_time_seconds       = 900
      wait_increment_seconds           = 60
      max_failure_wait_seconds         = 900
      minimum_quick_login_wait_seconds = 60
    }
  }

  dynamic "smtp_server" {
    for_each = var.smtp_host == null ? [] : [1]
    content {
      host = var.smtp_host
      from = "nao-responda@${var.dominio}"
    }
  }

}

resource "keycloak_realm_events" "tenant" {
  realm_id                     = keycloak_realm.tenant.id
  events_enabled               = true
  events_expiration            = 7776000 # 90 dias
  admin_events_enabled         = true
  admin_events_details_enabled = true
  events_listeners             = ["jboss-logging"]
}

# ---------------------------------------------------------------- Grupos

resource "keycloak_group" "grupo" {
  for_each = local.grupos_todos
  realm_id = keycloak_realm.tenant.id
  name     = each.value
}

# Papéis de realm beta-* (3.5). O papel de um grupo nativo vem de keycloak_group_roles abaixo.
resource "keycloak_role" "papel" {
  for_each = toset(var.grupos_beta)
  realm_id = keycloak_realm.tenant.id
  name     = each.value
}

# Grupos nativos do órgão (mapeamento_grupos). O mapeador de grupos LDAP reaproveita o grupo do realm
# com o mesmo nome e mantém o papel; quem está em TI-Prefeitura recebe beta-ti por herança de grupo.
resource "keycloak_group" "nativo" {
  for_each = local.nativos
  realm_id = keycloak_realm.tenant.id
  name     = each.value
}

resource "keycloak_group_roles" "nativo" {
  for_each = { for n, p in local.papeis_nativo : n => p if length(p) > 0 || local.mfa_nativo[n] }
  realm_id = keycloak_realm.tenant.id
  group_id = keycloak_group.nativo[each.key].id
  role_ids = concat(
    [for p in each.value : keycloak_role.papel[p].id],
    local.mfa_nativo[each.key] ? [keycloak_role.mfa_obrigatorio[0].id] : [],
  )
}

# ---------------------------------------------------------------- Escopo Beta (claims 3.4)

resource "keycloak_openid_client_scope" "beta" {
  realm_id               = keycloak_realm.tenant.id
  name                   = "beta"
  description            = "Claims do contrato beta.identidade/v1: groups, beta_tenant, beta_secretaria."
  include_in_token_scope = true
}

resource "keycloak_openid_group_membership_protocol_mapper" "groups" {
  realm_id        = keycloak_realm.tenant.id
  client_scope_id = keycloak_openid_client_scope.beta.id
  name            = "groups"
  claim_name      = "groups"
  full_path       = false # nomes do 3.5, sem caminho
}

resource "keycloak_openid_hardcoded_claim_protocol_mapper" "tenant" {
  realm_id        = keycloak_realm.tenant.id
  client_scope_id = keycloak_openid_client_scope.beta.id
  name            = "beta_tenant"
  claim_name      = "beta_tenant"
  claim_value     = var.realm
}

resource "keycloak_openid_user_attribute_protocol_mapper" "secretaria" {
  realm_id        = keycloak_realm.tenant.id
  client_scope_id = keycloak_openid_client_scope.beta.id
  name            = "beta_secretaria"
  user_attribute  = "beta_secretaria"
  claim_name      = "beta_secretaria"
}

# ---------------------------------------------------------------- Clientes OIDC

resource "keycloak_openid_client" "cliente" {
  for_each  = local.clientes
  realm_id  = keycloak_realm.tenant.id
  client_id = each.key
  name      = each.value.nome
  enabled   = true

  access_type                  = "CONFIDENTIAL"
  standard_flow_enabled        = true
  implicit_flow_enabled        = false
  direct_access_grants_enabled = false # sem password grant (3.2)
  service_accounts_enabled     = false

  pkce_code_challenge_method = "S256"

  # URI fixa, sem curinga (3.1).
  root_url            = "https://${each.value.host}.${var.dominio}"
  valid_redirect_uris = ["https://${each.value.host}.${var.dominio}${var.caminho_retorno}"]
  web_origins         = ["https://${each.value.host}.${var.dominio}"]
}

resource "keycloak_client_scope_assignments" "cliente" {
  for_each  = local.clientes
  realm_id  = keycloak_realm.tenant.id
  client_id = keycloak_openid_client.cliente[each.key].id

  optional_scopes = ["address", "phone", "offline_access", "microprofile-jwt"]
  default_scopes = [
    "profile",
    "email",
    "roles",
    "web-origins",
    keycloak_openid_client_scope.beta.name,
  ]
}

# ---------------------------------------------------------------- MFA para grupos escolhidos (3.6)
# O Keycloak não tem condição por grupo. Usa-se um papel de realm ligado aos grupos
# e a condição "conditional-user-role" no fluxo de navegador.

resource "keycloak_role" "mfa_obrigatorio" {
  count    = local.usa_mfa ? 1 : 0
  realm_id = keycloak_realm.tenant.id
  name     = "beta-mfa-obrigatorio"
}

resource "keycloak_group_roles" "mfa" {
  for_each = local.usa_mfa ? local.exigir_mfa : toset([])
  realm_id = keycloak_realm.tenant.id
  group_id = keycloak_group.grupo[each.value].id
  role_ids = [keycloak_role.mfa_obrigatorio[0].id]
}

resource "keycloak_authentication_flow" "navegador" {
  count       = local.usa_mfa ? 1 : 0
  realm_id    = keycloak_realm.tenant.id
  alias       = "beta-navegador"
  description = "Senha para todos; segundo fator para quem tem o papel beta-mfa-obrigatorio."
}

resource "keycloak_authentication_bindings" "navegador" {
  count        = local.usa_mfa ? 1 : 0
  realm_id     = keycloak_realm.tenant.id
  browser_flow = keycloak_authentication_flow.navegador[0].alias
  depends_on = [
    keycloak_authentication_execution.webauthn,
    keycloak_authentication_execution.otp,
  ]
}

resource "keycloak_authentication_execution" "cookie" {
  count             = local.usa_mfa ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_flow.navegador[0].alias
  authenticator     = "auth-cookie"
  requirement       = "ALTERNATIVE"
}

resource "keycloak_authentication_subflow" "formularios" {
  count             = local.usa_mfa ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_flow.navegador[0].alias
  alias             = "beta-formularios"
  requirement       = "ALTERNATIVE"
  depends_on        = [keycloak_authentication_execution.cookie]
}

resource "keycloak_authentication_execution" "senha" {
  count             = local.usa_mfa ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_subflow.formularios[0].alias
  authenticator     = "auth-username-password-form"
  requirement       = "REQUIRED"
}

resource "keycloak_authentication_subflow" "segundo_fator" {
  count             = local.usa_mfa ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_subflow.formularios[0].alias
  alias             = "beta-segundo-fator"
  requirement       = "CONDITIONAL"
  depends_on        = [keycloak_authentication_execution.senha]
}

resource "keycloak_authentication_execution" "condicao_papel" {
  count             = local.usa_mfa ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_subflow.segundo_fator[0].alias
  authenticator     = "conditional-user-role"
  requirement       = "REQUIRED"
}

resource "keycloak_authentication_execution_config" "condicao_papel" {
  count        = local.usa_mfa ? 1 : 0
  realm_id     = keycloak_realm.tenant.id
  execution_id = keycloak_authentication_execution.condicao_papel[0].id
  alias        = "beta-mfa-obrigatorio"
  config = {
    condUserRole = keycloak_role.mfa_obrigatorio[0].name
    negate       = "false"
  }
}

resource "keycloak_authentication_execution" "otp" {
  count             = local.usa_mfa && contains(var.mfa.metodos, "totp") ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_subflow.segundo_fator[0].alias
  authenticator     = "auth-otp-form"
  requirement       = contains(var.mfa.metodos, "webauthn") ? "ALTERNATIVE" : "REQUIRED"
  depends_on        = [keycloak_authentication_execution_config.condicao_papel]
}

resource "keycloak_authentication_execution" "webauthn" {
  count             = local.usa_mfa && contains(var.mfa.metodos, "webauthn") ? 1 : 0
  realm_id          = keycloak_realm.tenant.id
  parent_flow_alias = keycloak_authentication_subflow.segundo_fator[0].alias
  authenticator     = "webauthn-authenticator"
  requirement       = contains(var.mfa.metodos, "totp") ? "ALTERNATIVE" : "REQUIRED"
  depends_on        = [keycloak_authentication_execution.otp]
}

# ---------------------------------------------------------------- Provedores de identidade externos

resource "keycloak_oidc_identity_provider" "entra" {
  count        = contains(keys(local.idps_ativos), "entra") ? 1 : 0
  realm        = keycloak_realm.tenant.id
  alias        = "entra"
  display_name = "Microsoft Entra ID"

  authorization_url  = "https://login.microsoftonline.com/${local.idps_ativos["entra"].tenant_id}/oauth2/v2.0/authorize"
  token_url          = "https://login.microsoftonline.com/${local.idps_ativos["entra"].tenant_id}/oauth2/v2.0/token"
  jwks_url           = "https://login.microsoftonline.com/${local.idps_ativos["entra"].tenant_id}/discovery/v2.0/keys"
  issuer             = "https://login.microsoftonline.com/${local.idps_ativos["entra"].tenant_id}/v2.0"
  validate_signature = true
  client_id          = "beta-${var.realm}"
  client_secret      = var.segredos["idp-entra"]
  default_scopes     = "openid profile email"
  extra_config = {
    pkceEnabled = "true"
    pkceMethod  = "S256"
  }
  sync_mode   = "FORCE"
  trust_email = false
}

resource "keycloak_oidc_google_identity_provider" "google" {
  count         = contains(keys(local.idps_ativos), "google") ? 1 : 0
  realm         = keycloak_realm.tenant.id
  client_id     = "beta-${var.realm}"
  client_secret = var.segredos["idp-google"]
  # hd restringe a conta ao domínio institucional.
  hosted_domain = var.dominio
  trust_email   = false
  sync_mode     = "FORCE"
}

# gov.br: só cidadão (3.2). Endpoints do SSO do gov.br (não verificados em ambiente real).
resource "keycloak_oidc_identity_provider" "govbr" {
  count        = var.govbr_habilitar && contains(local.segredos_presentes, "idp-govbr") ? 1 : 0
  realm        = keycloak_realm.tenant.id
  alias        = "govbr"
  display_name = "gov.br"

  authorization_url  = "https://sso.acesso.gov.br/authorize"
  token_url          = "https://sso.acesso.gov.br/token"
  jwks_url           = "https://sso.acesso.gov.br/jwk"
  issuer             = "https://sso.acesso.gov.br/"
  validate_signature = true
  client_id          = "beta-${var.realm}"
  client_secret      = var.segredos["idp-govbr"]
  default_scopes     = "openid email profile"
  sync_mode          = "FORCE"
  trust_email        = false
}

# ---------------------------------------------------------------- Federação com o diretório (LDAP)

resource "keycloak_ldap_user_federation" "diretorio" {
  count    = var.ldap == null ? 0 : 1
  realm_id = keycloak_realm.tenant.id
  name     = var.ldap.nome_exibicao
  enabled  = true

  username_ldap_attribute = var.ldap.usuario_rdn
  rdn_ldap_attribute      = var.ldap.usuario_rdn
  uuid_ldap_attribute     = var.ldap.usuario_uuid
  user_object_classes     = var.ldap.object_classes
  connection_url          = var.ldap.url
  users_dn                = var.ldap.users_dn
  bind_dn                 = var.ldap.bind_dn
  bind_credential         = lookup(var.segredos, "ldap-bind", "")

  edit_mode                = "READ_ONLY" # conta somente leitura (3.2)
  vendor                   = "OTHER"
  search_scope             = "SUBTREE"
  import_enabled           = true
  trust_email              = true
  sync_registrations       = false
  full_sync_period         = var.ldap.sincronizar ? 86400 : -1
  changed_sync_period      = -1
  connection_timeout       = "10s"
  read_timeout             = "30s"
  validate_password_policy = false
}

resource "keycloak_ldap_user_attribute_mapper" "email" {
  count                       = var.ldap == null ? 0 : 1
  realm_id                    = keycloak_realm.tenant.id
  ldap_user_federation_id     = keycloak_ldap_user_federation.diretorio[0].id
  name                        = "mail"
  user_model_attribute        = "email"
  ldap_attribute              = "mail"
  read_only                   = true
  always_read_value_from_ldap = true
}

resource "keycloak_ldap_group_mapper" "grupos" {
  count                   = var.ldap == null ? 0 : 1
  realm_id                = keycloak_realm.tenant.id
  ldap_user_federation_id = keycloak_ldap_user_federation.diretorio[0].id
  name                    = "grupos"
  ldap_groups_dn          = var.ldap.groups_dn
  # Só os grupos do contrato (beta-*, sec-*, org-*) e os nativos de mapeamento_grupos.
  groups_ldap_filter                   = "(|(cn=beta-*)(cn=sec-*)(cn=org-*)${join("", [for n in sort(tolist(local.nativos)) : "(cn=${n})"])})"
  group_name_ldap_attribute            = "cn"
  group_object_classes                 = var.ldap.grupo_classes
  membership_attribute_type            = var.ldap.grupo_membro_tipo
  membership_ldap_attribute            = var.ldap.grupo_membro_atributo
  membership_user_ldap_attribute       = var.ldap.usuario_rdn
  mode                                 = "READ_ONLY"
  user_roles_retrieve_strategy         = "LOAD_GROUPS_BY_MEMBER_ATTRIBUTE"
  memberof_ldap_attribute              = "memberOf"
  drop_non_existing_groups_during_sync = false
  preserve_group_inheritance           = false
  depends_on                           = [keycloak_group.grupo, keycloak_group.nativo]
}
