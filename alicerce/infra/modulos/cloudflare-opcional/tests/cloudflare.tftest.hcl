mock_provider "cloudflare" {}

run "vazio_nao_cria_nada" {
  command = apply
  assert {
    condition     = length(output.workers) == 0 && length(output.paineis_access) == 0
    error_message = "opcional: sem entradas, nada é criado"
  }
}

run "access_exige_vpn_alternativa" {
  command = plan
  variables {
    conta_id = "conta-de-teste"
    access = {
      painel = { dominio = "painel.fundacaobeta.invalid", dominios_email = ["fundacaobeta.invalid"] }
    }
  }
  expect_failures = [cloudflare_zero_trust_access_policy.painel]
}

run "access_com_vpn_alternativa" {
  command = apply
  variables {
    conta_id               = "conta-de-teste"
    acesso_alternativo_vpn = true
    access = {
      painel = { dominio = "painel.fundacaobeta.invalid", dominios_email = ["fundacaobeta.invalid"] }
    }
  }
  assert {
    condition     = join(",", output.paineis_access) == "painel"
    error_message = "painel criado"
  }
}
