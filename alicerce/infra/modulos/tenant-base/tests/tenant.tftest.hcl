variables {
  tenant = {
    orgao   = "prefeitura-teste"
    ibge    = "3106705"
    porte   = "G"
    dominio = "teste.mg.gov.br"
    identidade = {
      realm = "beta-3106705"
      maquina = {
        provedor       = "ucs"
        dominio        = "ad.teste.mg.gov.br"
        kerberos_realm = "AD.TESTE.MG.GOV.BR"
      }
      aplicacao = {
        provedores = [
          { tipo = "ldap", ref = "maquina" },
          { tipo = "entra", tenant_id = "00000000-0000-0000-0000-000000000000", segredo_ref = "sops://identidade/entra" },
        ]
      }
      mfa = { exigir_para = ["beta-ti", "org-gabinete"] }
    }
    secretarias = { saude = { grupo = "sec-saude" } }
    apps        = ["glpi"]
  }
}

run "normaliza_o_tenant" {
  command = plan

  assert {
    condition     = output.prefixo == "beta-3106705"
    error_message = "o prefixo deve ser beta-<ibge>"
  }
  assert {
    condition     = length(output.grupos_beta) == 7
    error_message = "o contrato 3.5 define sete papéis beta-*"
  }
  assert {
    condition     = output.grupos_secretaria["saude"] == "sec-saude"
    error_message = "grupo da secretaria"
  }
  assert {
    condition     = join(",", output.grupos_org) == "org-gabinete"
    error_message = "org-* citado na exigência de MFA deve virar grupo"
  }
  assert {
    condition     = output.usa_ldap && contains(keys(output.provedores_idp), "entra") && !contains(keys(output.provedores_idp), "ldap")
    error_message = "ldap não é IdP de nuvem"
  }
  assert {
    condition     = output.hosts_apps["glpi"] == "glpi.teste.mg.gov.br"
    error_message = "host do aplicativo"
  }
  assert {
    condition     = output.backup.retencao_dias == 30 && output.dns.filtro == "blocky"
    error_message = "valores padrão de backup e dns"
  }
}

run "sem_ibge_usa_o_slug_do_realm" {
  command = plan
  variables {
    tenant = {
      orgao   = "consorcio-x"
      porte   = "M"
      dominio = "x.gov.br"
      identidade = {
        realm = "beta-consorcio-x"
        maquina = {
          provedor       = "samba-ad"
          dominio        = "ad.x.gov.br"
          kerberos_realm = "AD.X.GOV.BR"
        }
      }
    }
  }
  assert {
    condition     = output.id == "consorcio-x"
    error_message = "id vem do realm quando não há IBGE"
  }
}

run "rejeita_realm_master" {
  command = plan
  variables {
    tenant = {
      orgao   = "x"
      porte   = "P"
      dominio = "x.gov.br"
      identidade = {
        realm = "master"
        maquina = {
          provedor       = "ucs"
          dominio        = "ad.x.gov.br"
          kerberos_realm = "AD.X.GOV.BR"
        }
      }
    }
  }
  expect_failures = [var.tenant]
}

run "rejeita_porte_invalido" {
  command = plan
  variables {
    tenant = {
      orgao   = "x"
      porte   = "GG"
      dominio = "x.gov.br"
      identidade = {
        realm = "beta-x"
        maquina = {
          provedor       = "ucs"
          dominio        = "ad.x.gov.br"
          kerberos_realm = "AD.X.GOV.BR"
        }
      }
    }
  }
  expect_failures = [var.tenant]
}

run "rejeita_mfa_para_grupo_fora_do_contrato" {
  command = plan
  variables {
    tenant = {
      orgao   = "x"
      porte   = "P"
      dominio = "x.gov.br"
      identidade = {
        realm = "beta-x"
        maquina = {
          provedor       = "ucs"
          dominio        = "ad.x.gov.br"
          kerberos_realm = "AD.X.GOV.BR"
        }
        mfa = { exigir_para = ["ti-qualquer"] }
      }
    }
  }
  expect_failures = [var.tenant]
}

run "rejeita_segredo_em_claro" {
  command = plan
  variables {
    tenant = {
      orgao   = "x"
      porte   = "P"
      dominio = "x.gov.br"
      identidade = {
        realm = "beta-x"
        maquina = {
          provedor       = "ucs"
          dominio        = "ad.x.gov.br"
          kerberos_realm = "AD.X.GOV.BR"
        }
        aplicacao = {
          provedores = [{ tipo = "google", segredo_ref = "valor-direto" }]
        }
      }
    }
  }
  expect_failures = [var.tenant]
}
