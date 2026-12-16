mock_provider "docker" {}
mock_provider "random" {}

variables {
  prefixo = "beta-teste"
  rede    = "beta-teste"
  dominio = "teste.mg.gov.br"
}

run "desligado_por_padrao" {
  command = apply
  variables {
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = output.painel == null && length(docker_container.dokploy) == 0
    error_message = "sem habilitar, nada é criado"
  }
}

run "ligado_com_build_beta" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = output.painel == "http://127.0.0.1:3000" && output.host_painel == "painel-apps.teste.mg.gov.br"
    error_message = "painel só no loopback (L6)"
  }
  assert {
    condition     = docker_container.dokploy[0].ports[0].ip == "127.0.0.1"
    error_message = "o painel não é publicado em todas as interfaces"
  }
}

run "recusa_imagem_oficial_com_proprietary" {
  command = plan
  variables {
    habilitar      = true
    imagem_dokploy = "dokploy/dokploy:latest"
  }
  expect_failures = [var.imagem_dokploy]
}

run "aceita_imagem_oficial_apos_varredura" {
  command = plan
  variables {
    habilitar               = true
    imagem_dokploy          = "dokploy/dokploy:v0.0.0"
    aceitar_imagem_upstream = true
  }
}
