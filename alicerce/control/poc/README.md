# alicerce/control/poc

PoC do BETA Control (spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`): Fleet Free contra OpenUEM, no que cabe em Docker num Mac arm64. Resultados, fontes e o que não foi verificado estão em [ESTUDO.md](ESTUDO.md).

## Conteúdo

| Caminho | O que é | Estado |
|---|---|---|
| `testar.sh` | Testes curtos, sem rede e sem Docker (`BETA_COM_DOCKER=1` confere o Fleet no ar) | verde |
| `tabelas/conferir-tabelas.sh` | T11/CA10: falha se uma consulta usa tabela do osquery fora da lista | provado com os casos em `tabelas/casos/` |
| `tabelas/osquery-tabelas-proposta.txt` | Cópia de trabalho da proposta da seção 3.1 de `gestao/inventario-auditoria-lgpd` | proposta, não aprovada |
| `fleet/compose.yml`, `fleet/subir.sh` | Fleet Free v5.0.0 mínimo (MySQL 8, Redis 7, servidor), sem chave de licença | executado até gerar os pacotes fleetd |
| `agentes/` | Estações Debian 13 e Fedora 42 com systemd e inscrição do fleetd | escrito; inscrição não rodou |
| `openuem/subir.sh` | OpenUEM pelo compose oficial num commit fixo | escrito; não executado |
| `ferramentas/medir.sh` | RAM/CPU dos servidores e PSS dos agentes | escrito |
| `ferramentas/carga-fleet.sh` | T3 com `osquery-perf` do Fleet (200 a 1.000 agentes) | escrito; não executado |
| `resultados/` | Medição e extratos de fonte | parcial |

`segredos/` e `bin/` ficam fora do Git (`.gitignore`): senhas geradas na hora, segredo de inscrição, pacotes fleetd e o `fleetctl` baixado.

## Uso

```sh
sh alicerce/control/poc/testar.sh
sh alicerce/control/poc/tabelas/conferir-tabelas.sh alicerce/control/poc/tabelas/osquery-tabelas-proposta.txt consultas/*.yml
sh alicerce/control/poc/fleet/subir.sh            # rede e Docker
sh alicerce/control/poc/agentes/inscrever-fleet.sh 1
sh alicerce/control/poc/ferramentas/carga-fleet.sh 500
```

Quando `docs/dados/osquery-tabelas-aprovadas.md` existir, passe esse arquivo como LISTA. O script lê a primeira coluna de uma tabela Markdown com o nome entre crases.
