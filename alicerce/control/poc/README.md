# alicerce/control/poc

PoC do BETA Control (spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`). Pela decisão delegada D5 (17/12), o painel é o **Fleet Free compilado pela Beta sem `ee/`**, com SSO SAML no Keycloak; o OpenUEM fica como fallback. Resultados, fontes e o que não foi verificado estão em [ESTUDO.md](ESTUDO.md).

## Retomada

Provado em 17/12: as estações Debian 13 e Fedora 42 se inscrevem no Fleet; o OpenUEM sobe com uma estação inscrita; RAM e CPU foram medidas; o login SAML com o Keycloak 26.4 funciona; `--disable_tables` barra tabelas no agente; e o servidor Fleet compila e roda sem `ee/` (ESTUDO §11).

Falta: a carga T3 (osquery-perf, de 200 a 1.000 agentes) e a projeção para 7.000, que pararam por falta de disco; o painel web no build sem `ee/` (`make generate` com a tag `full`); e o build do fleetd/orbit sem `ee/` (L9).

## Conteúdo

| Caminho | O que é | Estado |
|---|---|---|
| `testar.sh` | Testes curtos, sem rede e sem Docker. `BETA_COM_DOCKER=1` confere Fleet, SAML e T12 | verde |
| `tabelas/conferir-tabelas.sh` | T11/CA10: falha se uma consulta usa tabela do osquery fora da lista | provado |
| `tabelas/osquery-tabelas-proposta.txt` | Cópia de trabalho da proposta da seção 3.1 de `gestao/inventario-auditoria-lgpd` | proposta, não aprovada |
| `fleet/compose.yml`, `fleet/subir.sh` | Fleet Free v5.0.0 oficial (MySQL 8, Redis 7, servidor amd64), sem chave de licença | provado |
| `fleet/build-semee.sh`, `fleet/semee/` | Build do servidor a partir da tag, sem `ee/`, com 20 substitutos da Beta | provado (darwin e linux arm64) |
| `fleet/subir-semee.sh` | Põe o servidor sem `ee/` no lugar do oficial, no mesmo banco | provado |
| `fleet/keycloak-saml.sh`, `fleet/testar-saml.py` | T10: Keycloak 26.4, cliente SAML, usuário observer e login sem navegador | provado |
| `agentes/` | Estações Debian 13 e Fedora 42 com systemd e fleetd | provado |
| `openuem/subir.sh`, `openuem/inscrever-agente.sh` | OpenUEM pelo compose oficial e agente 0.11.0 arm64 | provado |
| `ferramentas/medir.sh` | RAM/CPU dos servidores; PSS e CPU dos agentes | provado |
| `ferramentas/consulta-viva.sh` | Consulta ao vivo pela API (o `fleetctl` 5.0.0 exige wss) | provado |
| `ferramentas/conferir-premium.sh` | Respostas das rotas Premium e Free | provado |
| `ferramentas/carga-fleet.sh` | T3 com `osquery-perf` | escrito; não executado |
| `resultados/` | Medições, T10, T12, build sem `ee/` e extratos de fonte | — |

`segredos/` e `bin/` ficam fora do Git (`.gitignore`): senhas geradas na hora, segredo de inscrição, pacotes, `fleetctl`, fonte do Fleet, cache Go e binários.

## Uso

```sh
sh alicerce/control/poc/testar.sh
sh alicerce/control/poc/fleet/subir.sh                 # rede e Docker; gera pacotes fleetd
sh alicerce/control/poc/agentes/inscrever-fleet.sh 1
sh alicerce/control/poc/fleet/build-semee.sh           # rede, ~4 GB em segredos/
sh alicerce/control/poc/fleet/subir-semee.sh
sh alicerce/control/poc/fleet/keycloak-saml.sh
python3 alicerce/control/poc/fleet/testar-saml.py alicerce/control/poc/segredos/keycloak-auditor-senha
BETA_COM_DOCKER=1 sh alicerce/control/poc/testar.sh
```

Quando `docs/dados/osquery-tabelas-aprovadas.md` existir, passe esse arquivo como LISTA de `tabelas/conferir-tabelas.sh`.
