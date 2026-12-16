mock_provider "docker" {}

variables {
  prefixo             = "beta-teste"
  rede                = "beta-teste"
  dominios_bloqueados = ["bloqueado.exemplo", "outro.exemplo"]
  listas_bloqueio     = [{ nome = "hagezi-tif", url = "https://exemplo.invalid/tif.txt" }]
  zonas_internas      = { "ad.teste.mg.gov.br" = "10.0.0.10" }
  dados_locais        = { "permitido.teste.beta" = "10.20.30.40" }
}

run "politica_em_camadas" {
  command = apply

  assert {
    condition     = yamldecode(one(docker_container.blocky.upload).content).upstreams.groups.default == ["unbound:53"]
    error_message = "o Blocky encaminha ao Unbound"
  }
  assert {
    condition     = yamldecode(one(docker_container.blocky.upload).content).conditional.mapping["ad.teste.mg.gov.br"] == "10.0.0.10"
    error_message = "zona do diretório vai direto ao DNS do diretório"
  }
  assert {
    condition     = contains(yamldecode(one(docker_container.blocky.upload).content).blocking.clientGroupsBlock.default, "hagezi-tif")
    error_message = "lista remota ativa para o grupo padrão"
  }
  assert {
    condition     = strcontains(one(docker_container.blocky.upload).content, "bloqueado.exemplo")
    error_message = "domínios do tenant entram na lista"
  }
  assert {
    condition     = strcontains(one(docker_container.unbound.upload).content, "local-data: \"permitido.teste.beta. 60 IN A 10.20.30.40\"")
    error_message = "registro fixo no Unbound"
  }
  assert {
    condition     = output.filtro == "beta-teste-blocky" && output.endereco_dns == "dns"
    error_message = "saídas"
  }
}

run "dot_a_montante" {
  command = apply
  variables {
    upstream_dot = ["9.9.9.9@853#dns.quad9.net"]
  }
  assert {
    condition     = strcontains(one(docker_container.unbound.upload).content, "forward-tls-upstream: yes")
    error_message = "upstream DoT"
  }
}

run "rejeita_filtro_nao_implementado" {
  command = plan
  variables {
    filtro = "adguard"
  }
  expect_failures = [var.filtro]
}
