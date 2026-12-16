mock_provider "docker" {}

variables {
  prefixo = "beta-teste"
  rede    = "beta-teste"
  servicos_base = {
    arquivos = { pastas = [
      { nome = "saude", grupo = "sec-saude", cota_gb = 1000 },
      { nome = "administracao", grupo = "sec-administracao", cota_gb = 500 },
    ] }
    impressao   = { filas = [{ nome = "adm-recepcao" }] }
    dhcp        = { modo = "proxy" }
    implantacao = { manifesto_url = "https://implantacao.teste.mg.gov.br/manifesto.json" }
  }
}

run "so_o_espelho_por_padrao" {
  command = apply

  assert {
    condition     = output.espelho_container == "beta-teste-espelho" && output.arquivos_container == null && output.impressao_container == null
    error_message = "só o espelho OCI liga por padrão"
  }
  assert {
    condition     = output.dhcp_config.modo == "proxy" && output.dhcp_config.manifesto_url != null
    error_message = "dhcp_config sai renderizado para o Ansible"
  }
}

run "arquivos_e_impressao" {
  command = apply
  variables {
    habilitar = { espelho = true, arquivos = true, impressao = true }
  }

  assert {
    condition     = length(docker_volume.pasta) == 2 && output.cotas_gb["saude"] == 1000
    error_message = "um volume por pasta e cotas informadas"
  }
  assert {
    condition     = output.impressao_container == "beta-teste-impressao"
    error_message = "impressão ligada"
  }
}

run "tudo_desligado" {
  command = apply
  variables {
    habilitar = { espelho = false }
  }

  assert {
    condition     = output.espelho_container == null && output.espelho_volume == null
    error_message = "espelho desligado não cria nada"
  }
}
