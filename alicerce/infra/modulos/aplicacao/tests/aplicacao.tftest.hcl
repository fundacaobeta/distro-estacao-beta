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
    condition     = output.painel == null && output.registry == null && length(docker_service.dokploy) == 0
    error_message = "sem habilitar, nada é criado"
  }
}

run "ligado_sem_oidc_nao_sobe_proxy" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = length(docker_container.proxy) == 0 && output.painel == null
    error_message = "sem oidc não há proxy nem endereço de painel"
  }
  assert {
    condition     = output.host_painel == "painel-apps.teste.mg.gov.br" && output.registry == "localhost:5000"
    error_message = "endereços do painel e do registry"
  }
}

run "sem_redis" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = !contains(keys(docker_volume.dados), "redis") && length(keys(docker_volume.dados)) == 3
    error_message = "o Dokploy 0.31 não usa Redis: nenhum volume redis"
  }
}

run "swarm_e_etc_dokploy_do_host" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = docker_service.dokploy[0].name == "dokploy" && docker_service.postgres[0].name == "dokploy-postgres"
    error_message = "o Dokploy procura os serviços dokploy e dokploy-postgres"
  }
  assert {
    condition     = docker_network.dokploy[0].driver == "overlay" && docker_network.dokploy[0].attachable
    error_message = "rede dokploy-network overlay e attachable"
  }
  assert {
    condition = contains([for m in docker_service.dokploy[0].task_spec[0].container_spec[0].mounts : "${m.type}:${m.source}:${m.target}"],
    "bind:/etc/dokploy:/etc/dokploy")
    error_message = "/etc/dokploy é bind do host, com o mesmo caminho nos dois lados"
  }
  assert {
    condition = contains([for m in docker_service.dokploy[0].task_spec[0].container_spec[0].mounts : "${m.type}:${m.target}"],
    "bind:/var/run/docker.sock")
    error_message = "o Dokploy precisa do socket do Docker"
  }
  assert {
    condition     = contains([for s in docker_service.dokploy[0].task_spec[0].container_spec[0].secrets : s.file_name], "/run/secrets/postgres_password")
    error_message = "senha do Postgres por secret, não por URL"
  }
  assert {
    condition     = docker_service.dokploy[0].task_spec[0].container_spec[0].env["POSTGRES_PASSWORD_FILE"] == "/run/secrets/postgres_password" && !contains(keys(docker_service.dokploy[0].task_spec[0].container_spec[0].env), "DATABASE_URL")
    error_message = "POSTGRES_PASSWORD_FILE no lugar de DATABASE_URL"
  }
  assert {
    condition     = contains(docker_service.dokploy[0].task_spec[0].placement[0].constraints, "node.role==manager")
    error_message = "o Dokploy roda no manager"
  }
  assert {
    condition     = length(docker_service.dokploy[0].endpoint_spec) == 0
    error_message = "o Swarm só publica em todas as interfaces: o painel não publica porta (L6)"
  }
}

run "registry_local_so_no_loopback" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  assert {
    condition     = docker_container.registry[0].ports[0].ip == "127.0.0.1" && docker_container.registry[0].ports[0].internal == 5000
    error_message = "o registry fica no loopback"
  }
}

run "ligado_com_proxy_e_grupo" {
  command = apply
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
    oidc = {
      issuer_url  = "https://id.teste.mg.gov.br/realms/beta"
      url_publica = "https://painel-apps.teste.mg.gov.br"
    }
    oidc_client_secret = "valor-de-teste"
  }
  assert {
    condition     = output.painel == "http://127.0.0.1:4180" && docker_container.proxy[0].ports[0].ip == "127.0.0.1"
    error_message = "o proxy fica no loopback; o painel não é publicado em todas as interfaces"
  }
  assert {
    condition     = contains(docker_container.proxy[0].command, "--allowed-group=beta-ti") && contains(docker_container.proxy[0].command, "--code-challenge-method=S256")
    error_message = "só o grupo beta-ti passa, com PKCE S256"
  }
  assert {
    condition     = contains(docker_container.proxy[0].command, "--cookie-secure=true") && contains(docker_container.proxy[0].command, "--upstream=http://dokploy:3000")
    error_message = "cookie seguro em https e upstream no painel pela rede overlay"
  }
  assert {
    condition     = !anytrue([for c in docker_container.proxy[0].command : strcontains(c, "valor-de-teste")])
    error_message = "o segredo do cliente vai por variável de ambiente, não por argumento"
  }
}

run "oidc_com_grupo_vazio_e_recusado" {
  command = plan
  variables {
    habilitar      = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
    oidc = {
      issuer_url      = "https://id.teste.mg.gov.br/realms/beta"
      grupo_permitido = " "
      url_publica     = "https://painel-apps.teste.mg.gov.br"
    }
    oidc_client_secret = "valor-de-teste"
  }
  expect_failures = [var.oidc]
}

run "recusa_imagem_oficial_com_proprietary" {
  command = plan
  variables {
    habilitar      = true
    imagem_dokploy = "dokploy/dokploy:latest"
  }
  expect_failures = [var.imagem_dokploy]
}

run "recusa_imagem_oficial_com_registro_e_digest" {
  command = plan
  variables {
    habilitar      = true
    imagem_dokploy = "docker.io/dokploy/dokploy@sha256:1d4836323ae6db0ee0600d58fb097f974cf4e3915edcfd876733b87b56ff6df7"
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

run "aceita_build_beta_por_digest" {
  command = plan
  variables {
    habilitar      = true
    exigir_digest  = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo@sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
  }
}

run "exigir_digest_recusa_tag" {
  command = plan
  variables {
    habilitar      = true
    exigir_digest  = true
    imagem_dokploy = "registro.exemplo.invalid/beta/dokploy-nucleo:1.0.0"
  }
  expect_failures = [var.imagem_dokploy]
}
