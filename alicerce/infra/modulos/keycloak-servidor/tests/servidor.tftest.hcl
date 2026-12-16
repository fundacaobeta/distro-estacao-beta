mock_provider "docker" {}

variables {
  prefixo     = "beta-teste"
  rede        = "beta-teste"
  admin_senha = "senha-de-teste-123"
}

run "modo_dev" {
  command = apply
  assert {
    condition     = docker_container.keycloak.command == tolist(["start-dev"]) && output.url_interna == "http://keycloak:8080"
    error_message = "modo dev para laboratório"
  }
  assert {
    condition     = docker_container.keycloak.wait
    error_message = "o módulo só termina com o Keycloak saudável"
  }
}

run "producao_exige_banco_e_hostname" {
  command = plan
  variables {
    modo = "producao"
  }
  expect_failures = [docker_container.keycloak]
}

run "rejeita_senha_curta" {
  command = plan
  variables {
    admin_senha = "curta"
  }
  expect_failures = [var.admin_senha]
}
