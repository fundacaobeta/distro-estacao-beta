mock_provider "docker" {}

variables {
  prefixo = "beta-teste"
  rede    = "beta-teste"
}

run "tudo_desligado_por_padrao" {
  command = apply
  assert {
    condition     = length(output.servicos_ativos) == 0
    error_message = "o Workspace é opcional e nasce desligado"
  }
}

run "liga_servicos_sozinhos" {
  command = apply
  variables {
    servicos = {
      arquivos = { habilitar = true, imagem = "nextcloud:31-apache" }
      video    = { habilitar = true, imagem = "jitsi/web:stable" }
      email    = { habilitar = false }
    }
  }
  assert {
    condition     = join(",", output.servicos_ativos) == "arquivos,video"
    error_message = "cada serviço liga e desliga sozinho (R1)"
  }
}

run "recusa_suite_de_escritorio" {
  command = plan
  variables {
    servicos = {
      arquivos = { habilitar = true, imagem = "collabora/code:latest" }
    }
  }
  expect_failures = [var.servicos]
}

run "recusa_servico_desconhecido" {
  command = plan
  variables {
    servicos = { planilha = { habilitar = false } }
  }
  expect_failures = [var.servicos]
}
