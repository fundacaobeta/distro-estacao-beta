mock_provider "docker" {}
mock_provider "random" {}

variables {
  prefixo = "beta-teste"
  rede    = "beta-teste"
  maquina = {
    provedor       = "ucs"
    dominio        = "ad.teste.mg.gov.br"
    kerberos_realm = "AD.TESTE.MG.GOV.BR"
    replicas       = 2
  }
  grupos = ["beta-ti", "beta-servidor", "sec-saude", "sec-administracao"]
}

run "externo_entrega_especificacao_de_vm" {
  command = apply
  variables {
    modo  = "externo"
    porte = "G"
    ldap_externo = {
      url       = "ldaps://dc1.ad.teste.mg.gov.br"
      bind_dn   = "cn=beta-leitura,dc=ad,dc=teste,dc=mg,dc=gov,dc=br"
      users_dn  = "cn=users,dc=ad,dc=teste,dc=mg,dc=gov,dc=br"
      groups_dn = "cn=groups,dc=ad,dc=teste,dc=mg,dc=gov,dc=br"
    }
  }

  assert {
    condition     = output.vm_spec.instancias == 2 && output.vm_spec.recursos.ram_gb == 16
    error_message = "VM do porte G com duas réplicas"
  }
  assert {
    condition     = output.base_dn == "dc=ad,dc=teste,dc=mg,dc=gov,dc=br"
    error_message = "base DN derivada do domínio"
  }
  assert {
    condition     = output.ldap.url == "ldaps://dc1.ad.teste.mg.gov.br"
    error_message = "contrato LDAP repassado"
  }
  assert {
    condition     = length(docker_container.ldap) == 0
    error_message = "modo externo não cria contêiner"
  }
}

run "conteiner_de_teste" {
  command = apply
  variables {
    modo = "conteiner-teste"
  }

  assert {
    condition     = length(docker_container.ldap) == 1 && output.vm_spec == null
    error_message = "modo de teste cria o contêiner e não gera vm_spec"
  }
  assert {
    condition     = startswith(output.ldap.url, "ldap://") && output.ldap.grupo_membro_atributo == "uniqueMember" && output.ldap.grupo_membro_tipo == "DN" && output.ldap.groups_dn == "ou=groups,dc=ad,dc=teste,dc=mg,dc=gov,dc=br"
    error_message = "contrato LDAP do laboratório"
  }
  assert {
    condition     = length(output.usuarios_teste) == 2
    error_message = "dois usuários de teste"
  }
}

run "usuario_do_grupo_nativo" {
  command = apply
  variables {
    modo   = "conteiner-teste"
    grupos = ["beta-ti", "beta-servidor", "sec-saude", "sec-administracao", "TI-Prefeitura"]
  }

  assert {
    condition     = length(output.usuarios_teste) == 3 && contains(output.usuarios_teste, "nativo.teste")
    error_message = "com o grupo nativo existe o usuário nativo.teste"
  }
}

run "rejeita_modo_desconhecido" {
  command = plan
  variables {
    modo = "vm"
  }
  expect_failures = [var.modo]
}
