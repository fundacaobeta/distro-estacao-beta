mock_provider "keycloak" {}

variables {
  realm             = "beta-3106705"
  dominio           = "teste.mg.gov.br"
  grupos_beta       = ["beta-servidor", "beta-ti", "beta-admin-tenant"]
  grupos_secretaria = { saude = "sec-saude" }
  grupos_org        = ["org-gabinete"]
  apps              = ["glpi"]
  mfa               = { metodos = ["totp", "webauthn"], exigir_para = ["beta-ti", "org-gabinete"] }
  provedores_idp = {
    entra  = { tipo = "entra", tenant_id = "11111111-1111-1111-1111-111111111111" }
    google = { tipo = "google" }
  }
}

run "clientes_grupos_e_mfa" {
  command = apply

  assert {
    condition     = join(",", output.clientes) == "app-glpi,beta-control,beta-painel,beta-portal"
    error_message = "clientes padrão (3.1) mais um por aplicativo"
  }
  assert {
    condition     = length(output.grupos) == 5
    error_message = "grupos beta, sec e org"
  }
  assert {
    condition     = output.mfa_ativo
    error_message = "MFA deve ficar ativo com exigir_para preenchido"
  }
  assert {
    condition     = keycloak_openid_client.cliente["beta-portal"].pkce_code_challenge_method == "S256"
    error_message = "PKCE S256"
  }
  assert {
    condition     = !keycloak_openid_client.cliente["beta-portal"].implicit_flow_enabled && !keycloak_openid_client.cliente["beta-portal"].direct_access_grants_enabled
    error_message = "sem fluxo implícito e sem password grant (3.2)"
  }
  assert {
    condition     = alltrue([for c in keycloak_openid_client.cliente : !anytrue([for u in c.valid_redirect_uris : strcontains(u, "*")])])
    error_message = "URI de redirecionamento sem curinga (3.1)"
  }
  assert {
    condition     = length(keycloak_group_roles.mfa) == 2
    error_message = "papel de MFA ligado aos dois grupos exigidos"
  }
}

run "provedor_sem_segredo_e_pulado" {
  command = apply

  assert {
    condition     = length(output.idps_ativos) == 0 && join(",", output.idps_pendentes) == "entra,google"
    error_message = "sem segredo informado, nenhum IdP é criado"
  }
}

run "provedores_com_segredo_sao_criados" {
  command = apply
  variables {
    segredos = { "idp-entra" = "valor-de-teste", "idp-google" = "valor-de-teste" }
  }

  assert {
    condition     = join(",", output.idps_ativos) == "entra,google" && length(output.idps_pendentes) == 0
    error_message = "IdPs com segredo devem existir"
  }
  assert {
    condition     = keycloak_oidc_identity_provider.entra[0].authorization_url == "https://login.microsoftonline.com/11111111-1111-1111-1111-111111111111/oauth2/v2.0/authorize"
    error_message = "endpoint do Entra pelo tenant_id"
  }
  assert {
    condition     = keycloak_oidc_google_identity_provider.google[0].hosted_domain == "teste.mg.gov.br"
    error_message = "Google restrito ao domínio institucional"
  }
}

run "sem_mfa_nao_cria_fluxo" {
  command = apply
  variables {
    mfa = { metodos = ["totp"], exigir_para = [] }
  }

  assert {
    condition     = !output.mfa_ativo && length(keycloak_authentication_flow.navegador) == 0
    error_message = "sem exigir_para não há fluxo próprio"
  }
}

run "federacao_ldap_somente_leitura" {
  command = apply
  variables {
    ldap = {
      url       = "ldaps://ldap.teste.mg.gov.br"
      bind_dn   = "cn=leitura,dc=teste"
      users_dn  = "dc=teste"
      groups_dn = "ou=groups,dc=teste"
    }
    segredos = { "ldap-bind" = "valor-de-teste" }
  }

  assert {
    condition     = keycloak_ldap_user_federation.diretorio[0].edit_mode == "READ_ONLY"
    error_message = "conta de serviço somente leitura (3.2)"
  }
  # Padrão: posixGroup com memberUid e uid.
  assert {
    condition     = keycloak_ldap_group_mapper.grupos[0].membership_ldap_attribute == "memberUid" && keycloak_ldap_group_mapper.grupos[0].membership_attribute_type == "UID"
    error_message = "mapeador de grupos padrão: memberUid, tipo UID"
  }
}

run "federacao_ldap_grupos_por_dn" {
  command = apply
  variables {
    ldap = {
      url                   = "ldap://ldap:3893"
      bind_dn               = "cn=leitura,dc=teste"
      users_dn              = "dc=teste"
      groups_dn             = "ou=groups,dc=teste"
      grupo_classes         = ["groupOfUniqueNames"]
      grupo_membro_atributo = "uniqueMember"
      grupo_membro_tipo     = "DN"
    }
    segredos = { "ldap-bind" = "valor-de-teste" }
  }

  assert {
    condition     = keycloak_ldap_group_mapper.grupos[0].membership_ldap_attribute == "uniqueMember" && keycloak_ldap_group_mapper.grupos[0].membership_attribute_type == "DN" && contains(keycloak_ldap_group_mapper.grupos[0].group_object_classes, "groupOfUniqueNames")
    error_message = "grupos por DN (uniqueMember) chegam ao mapeador"
  }
}

run "mapeamento_grupos_nativos" {
  command = apply
  variables {
    mapeamento_grupos = {
      "beta-ti"       = ["TI-Prefeitura"]
      "beta-servidor" = ["Servidores", "TI-Prefeitura"]
      "org-gabinete"  = ["Gabinete.Nativo"]
    }
    ldap = {
      url                   = "ldap://ldap:3893"
      bind_dn               = "cn=leitura,dc=teste"
      users_dn              = "dc=teste"
      groups_dn             = "ou=groups,dc=teste"
      grupo_classes         = ["groupOfUniqueNames"]
      grupo_membro_atributo = "uniqueMember"
      grupo_membro_tipo     = "DN"
    }
    segredos = { "ldap-bind" = "valor-de-teste" }
  }

  assert {
    condition     = length(keycloak_group.nativo) == 3 && keycloak_group.nativo["TI-Prefeitura"].name == "TI-Prefeitura"
    error_message = "um grupo do realm por grupo nativo"
  }
  assert {
    condition     = length(keycloak_group_roles.nativo) == 3
    error_message = "papel ligado a cada grupo nativo (inclui o de MFA do org-gabinete)"
  }
  assert {
    condition     = join(",", output.papeis_grupos_nativos["TI-Prefeitura"]) == "beta-servidor,beta-ti,beta-mfa-obrigatorio"
    error_message = "TI-Prefeitura: beta-servidor, beta-ti e beta-mfa-obrigatorio"
  }
  assert {
    condition     = join(",", output.papeis_grupos_nativos["Servidores"]) == "beta-servidor"
    error_message = "Servidores: só beta-servidor (beta-servidor não exige MFA)"
  }
  assert {
    condition     = join(",", output.papeis_grupos_nativos["Gabinete.Nativo"]) == "beta-mfa-obrigatorio"
    error_message = "chave org-* não é papel: o grupo só herda beta-mfa-obrigatorio"
  }
  assert {
    condition     = keycloak_ldap_group_mapper.grupos[0].groups_ldap_filter == "(|(cn=beta-*)(cn=sec-*)(cn=org-*)(cn=Gabinete.Nativo)(cn=Servidores)(cn=TI-Prefeitura))"
    error_message = "o filtro do mapeador inclui os nomes nativos"
  }
}

run "rejeita_nome_nativo_com_metacaractere" {
  command = plan
  variables {
    mapeamento_grupos = { "beta-ti" = ["TI)(cn=*"] }
  }
  expect_failures = [var.mapeamento_grupos]
}

run "rejeita_nome_nativo_igual_a_grupo_beta" {
  command = plan
  variables {
    mapeamento_grupos = { "beta-ti" = ["beta-servidor"] }
  }
  expect_failures = [var.mapeamento_grupos]
}

run "rejeita_realm_master" {
  command = plan
  variables {
    realm = "master"
  }
  expect_failures = [var.realm]
}
