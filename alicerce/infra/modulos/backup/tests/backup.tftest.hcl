mock_provider "docker" {}
mock_provider "random" {}

variables {
  prefixo        = "beta-teste"
  rede           = "beta-teste"
  volumes_origem = { espelho = "beta-teste-espelho" }
}

run "repositorio_local" {
  command = apply

  assert {
    condition     = output.repositorio == "/repo" && output.volume_repo == "beta-teste-backup-repo"
    error_message = "repositório local num volume do tenant"
  }
  assert {
    condition     = strcontains(docker_container.restic[0].command[0], "--keep-within 30d") && strcontains(docker_container.restic[0].command[0], "restic check")
    error_message = "retenção e verificação de integridade no roteiro"
  }
}

run "s3_exige_endpoint" {
  command = plan
  variables {
    destino = "s3://backup-teste/tenant"
  }
  expect_failures = [var.endpoint_s3]
}

run "s3_com_endpoint" {
  command = apply
  variables {
    destino     = "s3://backup-teste/tenant"
    endpoint_s3 = "https://s3.exemplo.gov.br"
    segredos    = { "aws-access-key" = "x", "aws-secret-key" = "y" }
  }

  assert {
    condition     = output.repositorio == "s3:https://s3.exemplo.gov.br/backup-teste/tenant" && output.volume_repo == null
    error_message = "repositório S3 compatível"
  }
}

run "rejeita_destino_invalido" {
  command = plan
  variables {
    destino = "ftp://x"
  }
  expect_failures = [var.destino]
}

run "desligado" {
  command = apply
  variables {
    habilitar = false
  }
  assert {
    condition     = output.container == null && output.senha_restic == null
    error_message = "desligado não cria nada"
  }
}
