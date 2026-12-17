# ROADMAP: Estação Beta e BETA Alicerce

Este arquivo lista só as specs, a ordem e as dependências entre elas. Requisitos e tarefas ficam em cada spec (`docs/specs/<dominio>/<feature>/`), e as decisões ficam em `docs/adr/`.

A ordem considera a equipe mínima ([produto/equipe-ia-e-comunidade](../adr/produto/equipe-ia-e-comunidade.md)): cada onda só começa quando a anterior tem medição ou entrega verificável.

## Onda 0: Fundação
| Spec | Depende de |
|---|---|
| [laboratorio/laboratorio-e-benchmarks](laboratorio/laboratorio-e-benchmarks/spec.md) | — |
| [estacao/base-e-build](estacao/base-e-build/spec.md) | laboratorio-e-benchmarks, que decide a base |
| [laboratorio/bancada-x86](laboratorio/bancada-x86/spec.md) | laboratorio-e-benchmarks, estacao/travas-shadow-ti |
| [laboratorio/pendrives-de-teste](laboratorio/pendrives-de-teste/spec.md) | bancada-x86, estacao/base-e-build |
| [laboratorio/avaliacao-de-qualidade](laboratorio/avaliacao-de-qualidade/spec.md) | laboratorio-e-benchmarks, seguranca/cadeia-de-software-segura |
| [produto/governanca-e-licencas](produto/governanca-e-licencas/spec.md) | — |

## Onda 1: Estação
| Spec | Depende de |
|---|---|
| [estacao/edicoes-e-ambiente-grafico](estacao/edicoes-e-ambiente-grafico/spec.md) | base-e-build, laboratorio-e-benchmarks |
| [estacao/instalador-e-provisionamento](estacao/instalador-e-provisionamento/spec.md) | base-e-build, edicoes-e-ambiente-grafico. É dona do contrato de perfil |
| [estacao/travas-shadow-ti](estacao/travas-shadow-ti/spec.md) | base-e-build |
| [estacao/politicas-da-estacao](estacao/politicas-da-estacao/spec.md) | base-e-build, gestao/configuracao-como-codigo (contrato) |
| [estacao/navegador-gerenciado](estacao/navegador-gerenciado/spec.md) | base-e-build, servidores/dns-e-filtragem (DoH) |
| [aplicativos/beta-apps-artcraft](aplicativos/beta-apps-artcraft/spec.md) | base-e-build, laboratorio-e-benchmarks |

## Onda 2: Identidade e gestão
| Spec | Depende de |
|---|---|
| [identidade/servidor-de-identidade](identidade/servidor-de-identidade/spec.md) | — (é dona do contrato de identidade) |
| [identidade/identidade-na-estacao](identidade/identidade-na-estacao/spec.md) | servidor-de-identidade (contrato), base-e-build |
| [gestao/configuracao-como-codigo](gestao/configuracao-como-codigo/spec.md) | — (é dona do contrato do tenant) |
| [gestao/beta-control-uem](gestao/beta-control-uem/spec.md) | identidade-na-estacao, configuracao-como-codigo |
| [gestao/agente-beta](gestao/agente-beta/spec.md) | configuracao-como-codigo. É dona do contrato `beta.telemetria/v1` |
| [gestao/extensao-navegador](gestao/extensao-navegador/spec.md) | agente-beta (contrato), estacao/navegador-gerenciado |
| [gestao/inventario-auditoria-lgpd](gestao/inventario-auditoria-lgpd/spec.md) | beta-control-uem |

## Onda 3: Servidores e segurança
| Spec | Depende de |
|---|---|
| [servidores/servidor-de-aplicacao](servidores/servidor-de-aplicacao/spec.md) | servidor-de-identidade, configuracao-como-codigo |
| [servidores/servicos-de-base](servidores/servicos-de-base/spec.md) | servidor-de-identidade, configuracao-como-codigo, instalador-e-provisionamento |
| [servidores/dns-e-filtragem](servidores/dns-e-filtragem/spec.md) | servidor-de-identidade (zonas do diretório) |
| [seguranca/cadeia-de-software-segura](seguranca/cadeia-de-software-segura/spec.md) | base-e-build |
| [seguranca/deteccao-e-resposta](seguranca/deteccao-e-resposta/spec.md) | beta-control-uem, inventario-auditoria-lgpd |
| [seguranca/defesa-contra-malware](seguranca/defesa-contra-malware/spec.md) | travas-shadow-ti, deteccao-e-resposta, kit-windows, beta-workspace |
| [servidores/gerenciador-de-senhas](servidores/gerenciador-de-senhas/spec.md) | servidor-de-identidade, estacao/navegador-gerenciado, configuracao-como-codigo |
| [servidores/beta-workspace](servidores/beta-workspace/spec.md) | servidor-de-identidade, servidor-de-aplicacao (entra na 1.0: [servidores/workspace-na-versao-1](../adr/servidores/workspace-na-versao-1.md)) |

## Onda 4: Compatibilidade, hardware e setores
| Spec | Depende de |
|---|---|
| [aplicativos/compatibilidade-windows](aplicativos/compatibilidade-windows/spec.md) | beta-apps-artcraft, instalador-e-provisionamento |
| [estacao/kit-windows](estacao/kit-windows/spec.md) | gestao/beta-control-uem, identidade/servidor-de-identidade, estacao/politicas-da-estacao |
| [aplicativos/certificados-e-assinatura](aplicativos/certificados-e-assinatura/spec.md) | base-e-build, beta-apps-artcraft |
| [hardware/hardware-e-obsolescencia](hardware/hardware-e-obsolescencia/spec.md) | laboratorio-e-benchmarks |
| [setores/perfil-escola](setores/perfil-escola/spec.md) | instalador-e-provisionamento, dns-e-filtragem (edição Escolar: [estacao/edicoes-lite-comum-escolar](../adr/estacao/edicoes-lite-comum-escolar.md)) |
| [setores/perfil-saude-e-assistencia](setores/perfil-saude-e-assistencia/spec.md) | instalador-e-provisionamento, identidade-na-estacao |

## Onda 5: Negócio
| Spec | Depende de |
|---|---|
| [produto/operacao-gerenciada](produto/operacao-gerenciada/spec.md) | servidor-de-aplicacao, deteccao-e-resposta, governanca-e-licencas |

## Origem
As discussões que geraram estas specs estão nas issues #1 a #81 de `fundacaobeta/distro-estacao-beta`. O épico é a #13.
