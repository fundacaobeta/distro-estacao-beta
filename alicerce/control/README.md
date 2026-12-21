# alicerce/control

BETA Control: gestão de dispositivos (UEM) para Windows, macOS, Linux, Android e iOS.

**Estado: prova de conceito em contêiner (Docker no Mac arm64), sem produto instalável.** O diretório só tem a PoC em [`poc/`](poc/README.md). Não há ainda um BETA Control empacotado, assinado e publicado, e nada rodou em x86 real nem com 7.000 agentes (o máximo medido foi 5.000, simulados).

## O que existe

Pela decisão delegada D5 (17/12/2026), o painel é o **Fleet Free compilado pela Beta sem o código `ee/`**, com login SAML no Keycloak. O OpenUEM fica como alternativa documentada (subiu, foi medido e foi encerrado). Resultados, fontes e o que não foi verificado estão em [`poc/ESTUDO.md`](poc/ESTUDO.md).

| Item | Nível de prova |
|---|---|
| Fleet Free v5.0.0 oficial (MySQL 8, Valkey 8.1.13) com estações Debian 13 e Fedora 42 inscritas | Provado em contêiner |
| Servidor Fleet e agente fleetd/orbit compilados **sem `ee/`** (23 pacotes substitutos da Beta), com painel web, e `.deb` arm64 do agente | Provado (servidor em arm64; orbit em arm64 e amd64). Binários sem assinatura nem `go list -deps` no CI |
| Login SAML com Keycloak 26.4 no painel, em Chrome real sob https | Provado |
| Carga com 200 a 2.000 agentes simulados e reinício coletivo com 2.000 e 5.000 | Provado em arm64; projeção para 7.000, não medida |
| Telemetria do Fleet desligada com `enable_analytics=false`, em rede `--internal` | Provado; captura de 24 h não feita |
| Trava de tabelas do osquery (`--disable_tables`) e conferência do GitOps contra o pacote | Provado no texto e no agente; falta aplicar o GitOps do tenant |
| OpenUEM 0.11.0: servidor com uma estação inscrita, RAM e CPU medidas | Provado, depois encerrado |

## O que falta

Carga em x86 real e com 7.000 agentes; captura de pacotes de 24 h; assinar e publicar os binários; `fleetctl` do administrador sem `ee/`; aplicar o GitOps do tenant. A retenção e a base legal do inventário (`gestao/inventario-auditoria-lgpd`) dependem do encarregado e do jurídico: a spec é só documento.

**Specs**
- [gestao/beta-control-uem](../../docs/specs/gestao/beta-control-uem/spec.md)
- [gestao/inventario-auditoria-lgpd](../../docs/specs/gestao/inventario-auditoria-lgpd/spec.md)

**ADRs**
- [gestao/beta-control-uem-multiplataforma](../../docs/adr/gestao/beta-control-uem-multiplataforma.md)
