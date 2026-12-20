# ROADMAP: Estação Beta e BETA Alicerce

Este arquivo lista só as specs, a ordem e as dependências entre elas. Requisitos e tarefas ficam em cada spec (`docs/specs/<dominio>/<feature>/`), e as decisões ficam em `docs/adr/`.

A ordem considera a equipe mínima ([produto/equipe-ia-e-comunidade](../adr/produto/equipe-ia-e-comunidade.md)): cada onda só começa quando a anterior tem medição ou entrega verificável.

## Onda 0: Fundação
| Spec | Depende de | Estado |
|---|---|---|
| [laboratorio/laboratorio-e-benchmarks](laboratorio/laboratorio-e-benchmarks/spec.md) | — | protótipo provado em contêiner. Evidência: `lab/README.md`, `lab/resultados/rodada-1/` |
| [estacao/base-e-build](estacao/base-e-build/spec.md) | laboratorio-e-benchmarks, que decide a base | protótipo provado em contêiner. Evidência: `estacao/imagens/RESULTADOS.md` (três bases, edição Lite, arm64; boot e atualização em hardware não provados) |
| [laboratorio/bancada-x86](laboratorio/bancada-x86/spec.md) | laboratorio-e-benchmarks, estacao/travas-shadow-ti | protótipo provado em contêiner. Evidência: `lab/bancada-x86/RESULTADOS-DO-MAC.md`. Nada rodou em x86-64 real; isso depende de uma pessoa com a máquina |
| [laboratorio/pendrives-de-teste](laboratorio/pendrives-de-teste/spec.md) | bancada-x86, estacao/base-e-build | protótipo provado em contêiner. Evidência: `lab/pendrive/RESULTADOS-DO-MAC.md`. Nenhum boot em máquina real |
| [laboratorio/avaliacao-de-qualidade](laboratorio/avaliacao-de-qualidade/spec.md) | laboratorio-e-benchmarks, seguranca/cadeia-de-software-segura | protótipo provado em contêiner. Evidência: `ferramentas/avaliacao/`, `lab/resultados/avaliacoes/`. Roda no Mac sem rede, sem contêiner próprio |
| [produto/governanca-e-licencas](produto/governanca-e-licencas/spec.md) | — | só documento. Evidência: sem diretório próprio. `CONTRIBUTING.md`, `SECURITY.md` e `config/proibidos.yaml` aplicam parte |

## Onda 1: Estação
| Spec | Depende de | Estado |
|---|---|---|
| [estacao/edicoes-e-ambiente-grafico](estacao/edicoes-e-ambiente-grafico/spec.md) | base-e-build, laboratorio-e-benchmarks | protótipo provado em contêiner. Evidência: `estacao/pacotes/fontes/`, `lab/desktop/`, `estacao/imagens/RESULTADOS.md` |
| [estacao/edicao-workstation](estacao/edicao-workstation/spec.md) | edicoes-e-ambiente-grafico, travas-shadow-ti, base-e-build | desenho e políticas por perfil com teste estático; imagem Debian arm64 construída e verificada em contêiner em 18/12/2026 (8,71 GB, `verificar` ok; sem boot nem desktop); Fedora interrompido por disco e Alma não tentada. Evidência: `estacao/imagens/workstation/`, `estacao/politicas/desktop/workstation/`, `estacao/politicas/testes/test_workstation.py`. Em máquina real nada foi provado |
| [estacao/instalador-e-provisionamento](estacao/instalador-e-provisionamento/spec.md) | base-e-build, edicoes-e-ambiente-grafico. É dona do contrato de perfil | protótipo provado em contêiner. Evidência: `estacao/instalador/` (`motor/`, `firstboot/`, `ESTUDO.md`). Nenhuma instalação em disco real |
| [estacao/travas-shadow-ti](estacao/travas-shadow-ti/spec.md) | base-e-build | protótipo provado em contêiner. Evidência: `estacao/politicas/desktop/`, `estacao/politicas/testes/Dockerfile.debian13`. Secure Boot, USBGuard e polkit com sessão não são provados no Mac |
| [estacao/politicas-da-estacao](estacao/politicas-da-estacao/spec.md) | base-e-build, gestao/configuracao-como-codigo (contrato) | protótipo provado em contêiner. Evidência: `estacao/politicas/` (`eventos/`, `rede/`, `testes/`) |
| [estacao/navegador-gerenciado](estacao/navegador-gerenciado/spec.md) | base-e-build, servidores/dns-e-filtragem (DoH) | protótipo provado em contêiner. Evidência: `estacao/politicas/chromium/`, `estacao/politicas/certificados/` |
| [aplicativos/beta-apps-artcraft](aplicativos/beta-apps-artcraft/spec.md) | base-e-build, laboratorio-e-benchmarks | bloqueado: o ArtCraft não tinha app estável em 15/12/2026 (spec, §1), e os `.deb` não são versionados. Evidência: `lab/office/` só mede o ArtCraft como régua. Não há pacote nem catálogo próprio |

## Onda 2: Identidade e gestão
| Spec | Depende de | Estado |
|---|---|---|
| [identidade/servidor-de-identidade](identidade/servidor-de-identidade/spec.md) | — (é dona do contrato de identidade) | protótipo provado em contêiner. Evidência: `alicerce/identidade/laboratorio-ad/ESTUDO.md` (Samba AD e Keycloak). A prova de conceito do UCS não consta |
| [identidade/identidade-na-estacao](identidade/identidade-na-estacao/spec.md) | servidor-de-identidade (contrato), base-e-build | protótipo provado em contêiner. Evidência: `alicerce/identidade/laboratorio-ad/ESTUDO.md` (SSSD, login offline e revogação) |
| [gestao/configuracao-como-codigo](gestao/configuracao-como-codigo/spec.md) | — (é dona do contrato do tenant) | protótipo provado em contêiner. Evidência: `config/` (`testar.sh` offline no Mac), `alicerce/infra/ESTUDO.md` (`tofu test` e `apply` em laboratório) |
| [gestao/beta-control-uem](gestao/beta-control-uem/spec.md) | identidade-na-estacao, configuracao-como-codigo | protótipo provado em contêiner. Evidência: `alicerce/control/poc/ESTUDO.md` (Fleet Free e OpenUEM, Docker no Mac) |
| [gestao/agente-beta](gestao/agente-beta/spec.md) | configuracao-como-codigo. É dona do contrato `beta.telemetria/v1` | protótipo provado em contêiner. Evidência: `alicerce/agente/RESULTADOS.md` (arm64; nada em x86-64, Windows real ou máquina de 2 GB) |
| [gestao/extensao-navegador](gestao/extensao-navegador/spec.md) | agente-beta (contrato), estacao/navegador-gerenciado | protótipo provado em contêiner. Evidência: `alicerce/extensao-navegador/RESULTADOS.md` (Chromium 156 headless em Debian 13) |
| [gestao/inventario-auditoria-lgpd](gestao/inventario-auditoria-lgpd/spec.md) | beta-control-uem | só documento. Evidência: sem diretório próprio. A retenção e a base legal dependem do encarregado e do jurídico (spec R5) |

## Onda 3: Servidores e segurança
| Spec | Depende de | Estado |
|---|---|---|
| [servidores/servidor-de-aplicacao](servidores/servidor-de-aplicacao/spec.md) | servidor-de-identidade, configuracao-como-codigo | protótipo provado em contêiner. Evidência: `alicerce/servidor/poc/ESTUDO.md` (Dokploy v0.31.12 em `docker:28-dind`) |
| [servidores/servicos-de-base](servidores/servicos-de-base/spec.md) | servidor-de-identidade, configuracao-como-codigo, instalador-e-provisionamento | protótipo provado em contêiner. Evidência: `alicerce/infra/modulos/servicos-base/`, `alicerce/infra/ESTUDO.md` |
| [servidores/imagem-do-servidor](servidores/imagem-do-servidor/spec.md) | estacao/base-e-build, servidores/servidor-de-aplicacao, servidores/dns-e-filtragem | protótipo provado em contêiner. Evidência: `alicerce/servidor/imagem/ESTUDO.md` (composição P com 0 falhas, SCAP classificado) |
| [produto/site-da-estacao](produto/site-da-estacao/spec.md) | estacao/edicoes-e-ambiente-grafico, laboratorio/pendrives-de-teste | protótipo provado em contêiner. Evidência: `apps/estacao/` (build, 22 testes e respostas HTTP 200 locais) |
| [produto/site-do-alicerce](produto/site-do-alicerce/spec.md) | servidores/servidor-de-aplicacao, identidade/servidor-de-identidade | protótipo provado em contêiner. Evidência: `apps/alicerce/` (build, 22 testes e respostas HTTP 200 locais) |
| [produto/release-0-1-0](produto/release-0-1-0/spec.md) | todas as specs de domínio | só documento. Evidência: `docs/RELEASE-0.1.0.md`, `CHANGELOG.md` e `ci/release/preparar.sh` (a tag e a publicação dependem do dono) |
| [servidores/dns-e-filtragem](servidores/dns-e-filtragem/spec.md) | servidor-de-identidade (zonas do diretório) | protótipo provado em contêiner. Evidência: `lab/dns/` (dimensionamento) e `alicerce/infra/modulos/dns-filtro/`. `alicerce/dns/README.md` diz que ainda não há código |
| [seguranca/cadeia-de-software-segura](seguranca/cadeia-de-software-segura/spec.md) | base-e-build | protótipo provado em contêiner. Evidência: `ci/cadeia/` (ferramentas em contêineres com digest fixado), `config/assinatura/` |
| [seguranca/deteccao-e-resposta](seguranca/deteccao-e-resposta/spec.md) | beta-control-uem, inventario-auditoria-lgpd | protótipo provado em contêiner. Evidência: `lab/deteccao/ESTUDO.md` (Wazuh e CrowdSec em Debian 13 arm64) |
| [seguranca/defesa-contra-malware](seguranca/defesa-contra-malware/spec.md) | travas-shadow-ti, deteccao-e-resposta, kit-windows, beta-workspace | protótipo provado em contêiner. Evidência: `lab/antivirus/ESTUDO.md` (ClamAV em Debian 13 arm64) |
| [servidores/gerenciador-de-senhas](servidores/gerenciador-de-senhas/spec.md) | servidor-de-identidade, estacao/navegador-gerenciado, configuracao-como-codigo | protótipo provado em contêiner. Evidência: `alicerce/senhas/ESTUDO.md` (Vaultwarden 1.37.5, SSO com Keycloak) |
| [servidores/beta-workspace](servidores/beta-workspace/spec.md) | servidor-de-identidade, servidor-de-aplicacao (entra na 1.0: [servidores/workspace-na-versao-1](../adr/servidores/workspace-na-versao-1.md)) | protótipo provado em contêiner. Evidência: `alicerce/workspace/poc/ESTUDO.md` (Stalwart, Nextcloud e Jitsi, arm64) |

## Onda 4: Compatibilidade, hardware e setores
| Spec | Depende de | Estado |
|---|---|---|
| [aplicativos/compatibilidade-windows](aplicativos/compatibilidade-windows/spec.md) | beta-apps-artcraft, instalador-e-provisionamento | protótipo provado em contêiner. Evidência: `lab/wine/RESULTADOS.md`, `lab/wine/resultados/rodada-1.jsonl` |
| [estacao/kit-windows](estacao/kit-windows/spec.md) | gestao/beta-control-uem, identidade/servidor-de-identidade, estacao/politicas-da-estacao | protótipo provado em contêiner. Evidência: `estacao/windows/tests/`: análise estática e funções puras em PowerShell. Nenhuma instalação em Windows |
| [aplicativos/certificados-e-assinatura](aplicativos/certificados-e-assinatura/spec.md) | base-e-build, beta-apps-artcraft | protótipo provado em contêiner. Evidência: `estacao/politicas/certificados/testes/` (ICP-Brasil, Kerberos, token simulado). Sem token físico |
| [hardware/hardware-e-obsolescencia](hardware/hardware-e-obsolescencia/spec.md) | laboratorio-e-benchmarks | protótipo provado em contêiner. Evidência: `ferramentas/inventario/`, `pesquisa/compras/`, `modelos/compras/`. Roda no Mac com dados públicos; o inventário não rodou em máquinas de Betim |
| [setores/perfil-escola](setores/perfil-escola/spec.md) | instalador-e-provisionamento, dns-e-filtragem (edição Escolar: [estacao/edicoes-lite-comum-escolar](../adr/estacao/edicoes-lite-comum-escolar.md)) | só documento. Evidência: sem diretório próprio; as medições da Fase 0 (`tasks.md`) não foram feitas |
| [setores/perfil-saude-e-assistencia](setores/perfil-saude-e-assistencia/spec.md) | instalador-e-provisionamento, identidade-na-estacao | só documento. Evidência: sem diretório próprio |

## Onda 5: Negócio
| Spec | Depende de | Estado |
|---|---|---|
| [produto/operacao-gerenciada](produto/operacao-gerenciada/spec.md) | servidor-de-aplicacao, deteccao-e-resposta, governanca-e-licencas | só documento. Evidência: sem diretório próprio; a pergunta Q6 da spec está aberta |

## Estado
A coluna Estado diz o que existe de verdade, com o caminho da evidência. Os valores são estes:
- **só documento:** só spec, plano e tarefas, sem código nem medição.
- **protótipo provado em contêiner:** há código ou medição que rodou em contêiner (Docker Desktop, arm64, no Mac do dono) ou em testes locais sem rede no próprio Mac. Não prova hardware x86 nem Windows.
- **provado em máquina real:** rodou em máquina física, com hardware e sistema reais.
- **bloqueado:** o avanço depende de algo externo, que a coluna explica.

Resumo (39 specs): 31 protótipo provado em contêiner, 1 em desenho com teste estático (Workstation), 6 só documento, 1 bloqueado e 0 provado em máquina real. Nenhum resultado do repositório vem de máquina real, e a bancada x86 ([laboratorio/bancada-x86](laboratorio/bancada-x86/spec.md)) existe para produzir o primeiro.

## Origem
As discussões que geraram estas specs estão nas issues #1 a #81 de `fundacaobeta/distro-estacao-beta`. O épico é a #13.
