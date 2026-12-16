mock_provider "docker" {}
mock_provider "keycloak" {}
mock_provider "random" {}

variables {
  keycloak_admin_senha = "senha-de-teste-123"
}

run "monta_a_prefeitura_do_tfvars" {
  command = apply

  assert {
    condition     = output.realm != null && join(",", output.idps_pendentes) == "entra"
    error_message = "entra declarado no tenant e sem segredo fica pendente"
  }
  assert {
    condition     = output.vm_servidor_de_dominio.provedor == "ucs" && output.vm_servidor_de_dominio.instancias == 2
    error_message = "porte G com UCS e duas réplicas"
  }
  assert {
    condition     = output.dhcp_config.modo == "proxy"
    error_message = "dhcp em modo proxy"
  }
  assert {
    condition     = length(module.realm.clientes) == 5
    error_message = "três clientes padrão e dois aplicativos"
  }
}

run "com_segredo_do_entra_o_idp_e_criado" {
  command = apply
  variables {
    segredos = { "idp-entra" = "valor-de-teste", "idp-govbr" = "valor-de-teste" }
  }

  assert {
    condition     = length(output.idps_pendentes) == 0
    error_message = "nenhum provedor pendente"
  }
}
