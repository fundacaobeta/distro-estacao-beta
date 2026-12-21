# Estado da arte: agentes de estação que já existem

Pesquisa de 21/12/2026 (data de acesso de todas as fontes), a pedido do dono: "vamos usar o estado da arte das coisas que já existem, por exemplo o agent". Compara o BETA Agente (`gestao/agente-beta`) com dez componentes maduros, para integrar em vez de desenvolver (`produto/desenvolver-o-minimo`).

## Resumo

- Nenhum dos dez componentes cobre sozinho o que a spec `gestao/agente-beta` pede. O BETA Agente junta inventário, saúde, mensagens nativas da extensão de navegador, fila durável e envio por mTLS em um pacote por sistema.
- Fazem inventário com licença livre: osquery e agente do Wazuh (Windows, macOS e Linux, já no desenho) e agente do OpenUEM (só Windows e Debian/Ubuntu). O osquery mede 20 MB e o Wazuh 26 MB na medição própria da Beta (#60).
- OpenTelemetry Collector, Vector e Fluent Bit são transportes de métricas e logs. Nenhum faz inventário de software ou de hardware nos termos da spec, e o journald do OpenTelemetry não roda em macOS nem em Windows.
- Falco e auditd com laurel são só Linux e tratam de eventos de segurança. Servem de fonte para os eventos das travas, não de agente principal.
- Rudder é gestão de configuração com inventário. A RAM documentada é menor que 20 MB, mas ele exige um servidor próprio e a cobertura no Windows e no macOS não foi confirmada.
- A RAM do OpenTelemetry (contrib, 199,8 MiB parado) e a do Vector (relatos de 150 MiB e de OOM) ficam acima do orçamento de máquinas de 2 GB. O comparativo por requisito está na seção seguinte (passo 2).

## Método e limites

- **Licença e último release** vieram de `gh api` (arquivos LICENSE e lista de releases de cada repositório) em 21/12/2026. "Último release" é o último não pré-lançamento, salvo indicação.
- **RAM** só entra quando há fonte. Medição própria da Beta vem das ADRs e de `alicerce/control/poc/ESTUDO.md`. Número de blog ou de issue de terceiro está marcado como tal. O resto está "não confirmado".
- **"O que cobre" e "o que não cobre"** vêm do que as fontes citadas dizem. Onde a fonte não diz, está "não confirmado".
- Nenhum componente foi instalado ou medido nesta rodada. Nenhuma RAM abaixo foi reproduzida pela Beta, exceto as marcadas "medição própria".

## Tabela comparativa

| Componente | Licença | Último release | RAM típica documentada | O que cobre | O que não cobre | Risco recente |
|---|---|---|---|---|---|---|
| **osquery** | Apache-2.0 ou GPL-2.0, à escolha [1] | 5.24.1, 29/10/2026 (5.25.0 de 03/12/2026 é pré-lançamento) [2] | 20 MB de PSS, medição própria (5.24.1, Debian 13 arm64, #60). Limite padrão do watchdog: 200 MB de memória, segundo issue de 2018 [3] | Inventário por SQL nos três sistemas, consultas agendadas, vigilância de limites (watchdog) [3]. Já é o coletor atual (`gestao/osquery-ate-a-medicao-t3`) | Gestão de frota, fila durável própria e extensão de navegador: não confirmado nesta rodada | A 5.25.0 traz uma tabela `sshd_config` própria que colide com a do fleetd [4] |
| **Fleet orbit / fleetd** | MIT em `orbit/`. A pasta `ee/` tem licença própria (EE) [5] | fleetd 1.65.0, 10/12/2026 [4]. Servidor Fleet 5.0.1, 19/12/2026 [6] | PoC da Beta: 37 a 63 MB (orbit mais `osqueryd`) e 99 MB na primeira leitura (`alicerce/control/poc/ESTUDO.md`) | Empacota e atualiza o osquery, com instaladores para Windows, macOS e Linux [4][5]. Tabelas extras no osquery (`ai_tools`, `apple_accounts`) [4] | Não substitui o agente da Beta: sem mensagens nativas da extensão. O que o `ee/` libera: não confirmado | Fleet 5.0.0 (08/12/2026) tem mudanças incompatíveis. Remove o agente launcher e renomeia o processo `orbit` para `fleet` no Linux [4][7] |
| **Wazuh agent 5.x** | GPL-2.0 no agente. Motor em AGPL-3.0 e algumas bibliotecas em GPL-2.0 ou AGPL-3.0 [8] | v5.0.0, 15/12/2026 [9] | 26 MB, medição própria (#60). Documentação da 4.5: cerca de 35 MB em média [10] | Agente para Linux, Windows e macOS. Inventário de sistema, FIM, SCA, logs, Windows Event Channel [9][10] | Telemetria no contrato `beta.telemetria/v1` e mensagens nativas da extensão: não confirmado. O servidor 5.x exige indexador (3,3 a 3,5 GiB medidos, `seguranca/wazuh-5-agpl`) | Licença do motor mudou para AGPL (v5). A 5.0.0 corrige agente usando até 2x a memória em aarch64 com glibc 2.43 [9] |
| **OpenTelemetry Collector** (`hostmetrics`, `journald`) | Apache-2.0 [11] | v0.167.0, 10/12/2026 (contrib) [12] | Blog de terceiro: contrib 199,8 MiB e build enxuto com 10 componentes 45,1 MiB, parados após 10 s [13]. Documentação oficial de RAM: não confirmado | `hostmetrics`: CPU, disco e sistema de arquivos em todos os sistemas, com intervalo padrão de 1 min [14]. `journald`: lê o journal do systemd [15] | Inventário de software e hardware, mensagens nativas, fila durável própria: não confirmado. `journald` não suporta macOS nem Windows e exige o binário `journalctl` [15] | `journald` é alpha e `hostmetrics` está em beta para métricas e em desenvolvimento para logs [14][15]. Binário contrib de 420,3 MB [13] |
| **Vector** | MPL-2.0 [16] | v0.64.0, 14/12/2026 [17] | Relatos em issues, não documentação: 150 MiB contra 25 MiB do Fluent Bit na mesma carga [18]. Médio de dezenas de MB com OOM ocasional em contêiner de 300 MB [19] | Coleta, transforma e roteia logs, métricas e traces, em Rust [20] | Inventário, mensagens nativas, gestão de configuração do agente: não confirmado. Fontes `host_metrics` e `journald` e suporte por sistema: não confirmado nesta rodada | Discussão aberta em 2026 sobre memória que cresce até o OOM do systemd [21] |
| **Fluent Bit** | Apache-2.0 [22] | v5.2.2, 15/12/2026 [23] | Cerca de 450 KB segundo a documentação oficial, valor de projeto sem carga real [22]. Em uma issue do Vector: 25 MiB sob carga [18] | Coleta e encaminha logs e métricas, com mais de 100 plugins e OTLP nativo [22] | Inventário, mensagens nativas, fila durável própria e suporte por sistema: não confirmado | Não confirmado |
| **Falco** | Apache-2.0 [24] | 0.45.2, 29/10/2026 [25] | Não confirmado. Aloca buffers por CPU, ajustáveis em `buf_size_preset` [26] | Detecção de comportamento anômalo no Linux por syscalls. Driver `modern_ebpf` é o padrão desde a 0.38.0 e em geral pede kernel 5.8 ou mais [26][27] | Só Linux [28]. Inventário, saúde e telemetria de aplicativo: fora do escopo da ferramenta | Pode descartar eventos de syscall sob carga, com página de diagnóstico própria [26] |
| **auditd com laurel** | laurel: GPL-3.0. auditd: não verificado [29] | laurel v0.8.3, 14/12/2026 [30] | Não confirmado. O laurel documenta desempenho em `performance.md`, mas a página lida não traz número de memória [31] | Converte eventos do auditd em JSON enriquecido, no próprio host, com o processo pai [29] | Só Linux. Não faz inventário, saúde nem envio | Projeto pequeno, com 4 releases em julho e dezembro de 2026 [30] |
| **OpenUEM agent** | Apache-2.0 [32] | v0.11.0, 10/03/2026. Último commit em 29/11/2026 [33] | Não confirmado | Inventário e relato ao servidor por NATS. Instala pacotes pelo WinGet. Inclui servidor SFTP e proxy VNC [34] | Só Windows e Debian/Ubuntu "por enquanto" [34]. macOS e demais distribuições: sem agente. Mensagens nativas da extensão: não confirmado | 44 estrelas no GitHub. Intervalo de 3 meses entre releases [33] |
| **Rudder** | GPL-3.0 no repositório principal. Licença do agente: não verificado [35] | 9.2.2, 03/12/2026 [36] | Documentação 8.1: menos de 20 MB e até 500 MB de disco livre [37] | Aplica configuração com execução completa abaixo de 10 s para centenas de itens, e faz inventário [37] | Suporte do agente em macOS e Windows: não confirmado. Telemetria no contrato `beta.telemetria/v1` e extensão de navegador: não confirmado | Servidor exige PostgreSQL 13 ou mais e JVM [38]. Peso operacional maior que o de um agente isolado |

## Fontes

Acesso em 21/12/2026. Os itens de `gh api` foram lidos pelo `gh` autenticado.

1. https://github.com/osquery/osquery/blob/master/LICENSE (e `LICENSE-Apache-2.0`, `LICENSE-GPL-2.0`)
2. https://github.com/osquery/osquery/releases
3. https://github.com/osquery/osquery/issues/4300 (limites do watchdog, issue de 2018, pode estar defasada) e https://osquery.readthedocs.io/en/stable/deployment/performance-safety/
4. https://github.com/fleetdm/fleet/blob/main/orbit/CHANGELOG.md (1.65.0, 10/12/2026)
5. https://github.com/fleetdm/fleet/blob/main/LICENSE, https://github.com/fleetdm/fleet/blob/main/orbit/LICENSE e https://github.com/fleetdm/fleet/blob/main/ee/LICENSE
6. https://github.com/fleetdm/fleet/releases (fleet-v5.0.1)
7. https://github.com/fleetdm/fleet/releases/tag/fleet-v5.0.0
8. https://github.com/wazuh/wazuh/blob/main/LICENSE
9. https://github.com/wazuh/wazuh/releases/tag/v5.0.0
10. https://github.com/wazuh/wazuh-documentation/blob/4.5/source/installation-guide/wazuh-agent/index.rst e https://documentation.wazuh.com/current/getting-started/components/wazuh-agent.html
11. https://github.com/open-telemetry/opentelemetry-collector-contrib (licença Apache-2.0 pela API do GitHub)
12. https://github.com/open-telemetry/opentelemetry-collector-contrib/releases
13. https://devops-daily.com/posts/opentelemetry-collector-custom-build-resource-detectors (blog de terceiro, número não oficial)
14. https://github.com/open-telemetry/opentelemetry-collector-contrib/blob/main/receiver/hostmetricsreceiver/README.md
15. https://github.com/open-telemetry/opentelemetry-collector-contrib/blob/main/receiver/journaldreceiver/README.md
16. https://github.com/vectordotdev/vector (licença MPL-2.0 pela API do GitHub)
17. https://github.com/vectordotdev/vector/releases
18. https://github.com/vectordotdev/vector/issues/22036
19. https://github.com/vectordotdev/vector/issues/22893
20. https://github.com/vectordotdev/vector/blob/master/AGENTS.md
21. https://github.com/vectordotdev/vector/discussions/27004
22. https://docs.fluentbit.io/manual/about/fluentd-and-fluent-bit
23. https://github.com/fluent/fluent-bit/releases (v5.2.2)
24. https://github.com/falcosecurity/falco (licença Apache-2.0 pela API do GitHub)
25. https://github.com/falcosecurity/falco/releases
26. https://falco.org/docs/troubleshooting/dropping/
27. https://falco.org/docs/event-sources/drivers/ e https://falco.org/docs/troubleshooting/start-up-error/
28. https://github.com/falcosecurity/falco/blob/master/README.md ("cloud native runtime security tool for Linux")
29. https://github.com/threathunters-io/laurel/blob/master/README.md
30. https://github.com/threathunters-io/laurel/releases
31. https://github.com/threathunters-io/laurel/blob/master/performance.md
32. https://github.com/open-uem/openuem-agent/blob/main/LICENSE
33. https://github.com/open-uem/openuem-agent/releases
34. https://github.com/open-uem/openuem-agent/blob/main/README.md
35. https://github.com/Normation/rudder (licença GPL-3.0 pela API do GitHub)
36. https://github.com/Normation/rudder/releases
37. https://docs.rudder.io/reference/8.1/architecture_and_dependencies.html
38. https://docs.rudder.io/reference/9.0/installation/requirements.html

Medições próprias da Beta (#60) e a PoC do Fleet: `docs/adr/gestao/agente-beta-em-rust.md`, `docs/adr/gestao/limite-de-dois-agentes-residentes.md` e `alicerce/control/poc/ESTUDO.md`.
