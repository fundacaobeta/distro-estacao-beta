# Estudo: detecção e resposta em laboratório

Data da execução: 2026-12-17 (relógio da VM do Docker). Máquina: macOS arm64, Docker Desktop com 7,7 GiB de RAM e 10 CPUs.

## O que foi provado

| Item | Resultado | Evidência |
|---|---|---|
| T1: Wazuh manager 4.14.11 (pacote oficial arm64) sobe em contêiner Debian 13 slim com 2 GiB de limite | provado | `wazuh-control status`: analysisd, remoted, authd, db, apid e execd rodando |
| T1: dois agentes (estação Debian 13 e servidor de identidade) se inscrevem por `agent-auth` e ficam `Active` | provado | `agent_control -l`: 001 `estacao-01` Active, 002 `identidade-01` Active |
| T1: eventos chegam ao manager | provado | `alerts.json` recebeu 1,5 MB de alertas em 2 min, entre eles o resumo `sca` do manager (CIS Debian 13 Benchmark, nota 43, 80 aprovados e 103 reprovados). Não conferi, por agente, quais eventos chegaram além do estado `Active` |
| Os decoders e regras de `estacao/politicas/eventos` mais os novos carregam | provado | `wazuh-analysisd -t` sem erro depois de trocar `<prefix>` (inválido) por `<prematch type="pcre2">` |
| T8: licenças | provado, ver tabela abaixo | `licencas.tsv` guarda URL raw e sha256 de cada arquivo lido |
| RAM em repouso (2 agentes, nenhum ataque) | medido uma vez, ver abaixo | `docker stats --no-stream` |

**Indexador não subiu.** O manager roda sem Wazuh Indexer. Os alertas ficam em `alerts.json` e `alerts.log`. O `indexer-connector` do manager registra `Failed to sync agent: No available server` em loop, sem efeito sobre os alertas. Indexador e painel não foram tentados: o limite de disco, ver "Interrupção".

## Rodada 3 (17/12, depois do reinício do Docker)

A sessão que retomou esta frente terminou sem relatório. O que está abaixo vem só dos arquivos de resultado que ela gravou. O texto foi escrito pelo coordenador e não acrescenta nada além desses arquivos.

Fonte: `resultados/t3-rodada3.txt`. A terceira coluna é o tempo até o alerta, em segundos.

| Caso | Regra Beta | Nível | Tempo até o alerta (s) |
|---|---|---|---|
| Força bruta no Keycloak (14 tentativas com 401) | 100601, depois 100602 | 5, depois 10 | 2,59 e 4,55 |
| Binário novo executado em `/tmp` | 100610 | 9 | 0,16 |
| Binário novo executado em `$HOME` | 100610 | 9 | 0,10 |
| Alteração em `/etc/sudoers.d` | 100611 | 12 | 0,10 |
| USB bloqueado pelo USBGuard | 100521 | 8 | 1,72 |
| `sudo` negado | 100531 | 10 | 3,15 |
| `fapolicyd` negou execução em `/home` | 100510 | 10 | 1,19 |
| Varredura de portas (nmap) | 100574, depois 100575 | 4, depois 9 | 3,13 e 3,15 |

**RAM.** Fonte: `resultados/ram-repouso.tsv` e `ram-pos-ssh.tsv`.

| Contêiner | Repouso | Depois da força bruta SSH |
|---|---|---|
| Manager | 391 MiB | 519 MiB |
| Estação | 29 a 30 MiB | 66 MiB |
| Identidade | 26 MiB | 50 MiB |

**Não confirmado nesta rodada, porque não há arquivo de resultado:**
- a resposta ativa limitada a `firewall-drop` (T6);
- o CrowdSec com bouncer;
- o alerta da força bruta SSH em si (só existe a medição de RAM depois dela).

## Interrupção (rodadas 1 e 2, já superada pela rodada 3)

Às ~00:24 (relógio da VM) o disco do Mac ficou com 1,3 GB livres (outros agentes escreviam ao mesmo tempo; o Docker tinha 11 GB de cache de build). O Docker Desktop passou o sistema de arquivos da VM para somente leitura. Depois disso `docker run` falha com `write ...meta.db: read-only file system`, e dentro de cada contêiner qualquer escrita falha. O disco voltou para 9 GB livres, mas a VM continua somente leitura. Recuperar exige reiniciar o Docker Desktop, o que derruba os contêineres dos outros agentes. Não reiniciei. `[humano]`

Por isso **não foram executados**: os casos de ataque (T3), a prova da resposta ativa (T6), o CrowdSec com bouncer e a medição de RAM sob carga. O primeiro caso tentado (`binario-tmp`, `sudoers`) já caiu depois da interrupção e não vale como resultado: devolveu "SEM ALERTA" porque o contêiner estava somente leitura, não porque a regra falhou. A imagem do CrowdSec (`Dockerfile.crowdsec`) foi interrompida durante o build e nunca rodou.

## RAM medida (único instantâneo, ~1 min depois do início, sem ataque)

| Contêiner | RAM | Limite |
|---|---|---|
| Manager Wazuh (com 2 agentes, SCA rodando) | 469 MiB | 2 GiB |
| Agente da estação (inclui rsyslog e sshd) | 34 MiB | 512 MiB |
| Agente da identidade | 28 MiB | 512 MiB |
| Keycloak 26.4 `start-dev` (H2) | 427 MiB | 1 GiB |

Isso é o piso de P. Falta a medição sob ataque e depois de horas.

## O que está escrito e não foi executado

- `ataques/rodar.sh`: nove casos (ssh, keycloak, varredura, binario-tmp, binario-home, sudoers, usb, sudo-negado, fapolicyd), com tempo até cada alerta em `alerta-apos.py`. O tempo é o do `timestamp` do alerta no manager menos o instante de início do ataque, ambos no relógio da VM.
- Regras 100600 a 100602 (Keycloak) dependem do formato do log do Keycloak 26.4. O decoder segue o formato documentado de `org.keycloak.events` (tipo, realmName, clientId, ipAddress, error), **não conferido contra uma linha real**.
- Regras 100610 e 100611 dependem de o syscheck entregar `syscheck.perm_after` com `x`. Não conferido.
- Varredura de portas: exige o log do nftables (`beta-nft:entrada-negada`) dentro do contêiner. O kernel da VM costuma não entregar `LOG` de netns de contêiner ao `rsyslog`. Não testado; se não funcionar, a varredura só é detectável no host real (regras 100574 e 100575 já existem, testadas com amostra escrita em `estacao/politicas/eventos`).
- USB e fapolicyd: seriam **simulados** (linha no formato do daemon injetada no audit.log e no syslog). USBGuard e fapolicyd não rodam em contêiner.
- T6: o `aplicar-manager.sh` apaga do `ossec.conf` todos os comandos de resposta ativa que não estão em `acoes-resposta.yaml` (hoje só `firewall-drop`, expira em 600 s). A prova pretendida: `agent_control -b 203.0.113.9 -f firewall-drop0 -u 001` executa; `-f disable-account0` e `-f host-deny0` são recusados pelo manager. Não executado.
- T5 (isolamento por tenant): só documentação, abaixo.

## T5: isolamento por tenant (documentação, sem teste)

O Wazuh Indexer (OpenSearch) permite roles com `index_permissions` por padrão de índice e segurança por documento, e o Wazuh agrupa agentes em grupos. Um modelo compartilhado em P exigiria: um grupo de agentes por tenant, um padrão de índice por tenant (o Wazuh grava em `wazuh-alerts-4.x-AAAA.MM.DD`; separar por tenant exige ajustar o `filebeat`/pipeline ou usar segurança por documento sobre o campo `agent.labels`), e uma role de leitura por tenant. Nada disso foi lido na documentação oficial nem testado nesta rodada. O ponto frágil conhecido: sem separação por documento, qualquer role com acesso ao padrão `wazuh-alerts-*` lê todos os tenants. Proposto como **a testar** em T5, com indexador.

## T8: licenças lidas na fonte (arquivo LICENSE ou COPYING no GitHub, 2026-12-17)

| Componente | Spec dizia | Lido na fonte | Observação |
|---|---|---|---|
| fail2ban | GPL (não verificado) | **GPL-2.0** (texto da v2 no COPYING; README: "licensed under the GNU General Public License v2") | Sem pendência. |
| Falco | Apache-2.0 | **Apache-2.0** (COPYING do `falco` e do `libs`) | Os drivers do kernel do `libs` têm avisos próprios em `NOTICES`; não lidos. Marcar "drivers: não verificado". |
| Zeek | BSD | **BSD de 3 cláusulas** (UC/LBNL/ICSI) | Sem pendência. |
| AIDE | GPL (não verificado) | **GPL-2.0** (COPYING é o texto da v2) | "ou posterior" não conferido. |
| MISP | AGPL (não verificado) | **AGPL-3.0** (ramo 2.5) | Sem pendência. |
| Grafana | AGPL-3.0 | **AGPL-3.0-only** por padrão; `LICENSING.md` lista pastas Apache-2.0 (`packages/grafana-data`, `grafana-ui`, `grafana-runtime` entre outras) | Servidor AGPL; bibliotecas de plugin Apache. |
| Loki | AGPL-3.0 | **AGPL-3.0-only** por padrão; pasta `clients/` e outras em Apache-2.0 | Idem. |
| Prometheus | Apache-2.0 | **Apache-2.0** | Sem pendência. |
| CrowdSec (motor) | a confirmar | **MIT** | Regras do hub também MIT (README). |
| `cs-firewall-bouncer` | — | **MIT** | Sem pendência. |
| Suricata | GPL-2.0 | **GPL-2.0** | Sem pendência. |
| auditd (audit-userspace) | GPL-2.0 | **GPL-2.0** (COPYING; as bibliotecas do mesmo projeto costumam ser LGPL, não lido) | Sem pendência para o daemon. |
| OpenSearch | Apache-2.0 | **Apache-2.0** | Sem pendência. |
| Elasticsearch | AGPL (opção) | Padrão: **trilicença** AGPL-3.0-only, SSPL v1 e Elastic License 2.0; `x-pack` só Elastic License 2.0 | A opção AGPL cobre o núcleo; x-pack não entra. |
| Wazuh 4.14.11 | GPL-2.0 | **GPL-2.0** com exceção de ligação a OpenSSL (tag `v4.14.11`) | **Achado:** a ramo `main` (série 5) passa o motor `src/engine/` para **AGPL-3.0 ou posterior** e dá licença dupla GPL-2.0/AGPL a bibliotecas compartilhadas. Fixar a versão 4.14 e reler a licença a cada salto de série. |
| Wazuh Indexer | — | repositório `wazuh/wazuh-indexer`: `LICENSE` não encontrado no ramo `main` (404) | **Não verificado.** Baseado em OpenSearch (Apache-2.0); conferir o repositório e o pacote. |

Pendência restante em T8: licença do Wazuh Indexer, drivers do Falco e o "ou posterior" do AIDE.

## CrowdSec e privacidade (insumo para T4, não substitui a revisão do encarregado)

Documentação oficial da Central API (https://docs.crowdsec.net/docs/next/central_api/intro, lida em 2026-12-17): o motor envia "signal meta-data" a cada alerta, **a menos que se desligue**, e informa a lista de cenários habilitados no login para receber a lista comunitária. Ou seja: receber a lista comunitária implica falar com a API central e informar cenários. Modo só local (sem inscrição na CAPI) não foi testado. fail2ban (GPL-2.0, local, sem chamada externa) não tem esse ponto. Em P a regra segura continua sendo fail2ban até T4 ser concluída. `[humano]` encarregado.

## Ajustes sugeridos às specs

1. `seguranca/deteccao-e-resposta/plan.md` §2: trocar "não verificado" pelas licenças acima; acrescentar a nota sobre a série 5 do Wazuh (AGPL no motor) e fixar a série 4.14.
2. Mesmo plano: o "agente Wazuh" do pacote `estacao-beta-seguranca` custa cerca de 30 MiB de RAM em repouso (agente com rsyslog e sshd); o manager sem indexador, cerca de 470 MiB com dois agentes. Usar como piso de P.
3. `estacao/politicas/eventos`: o decoder do Keycloak não existe lá; está aqui (`wazuh/beta-deteccao_decoders.xml`). Se o contrato de identidade fixar o formato do log, mover para o domínio dono.
4. O `ossec.conf` padrão do Wazuh define sete comandos de resposta ativa (`disable-account`, `restart-wazuh`, `host-deny`, `route-null`, `netsh`...). A lista fechada (CA6) exige apagar os não listados; `acoes/aplicar-manager.sh` faz isso.

## Itens `[humano]`

- Liberar espaço no Mac e reiniciar o Docker Desktop (ou autorizar que eu reinicie). Sem isso nenhum teste em contêiner roda.
- Encarregado: privacidade do CrowdSec (T4, T24).
- Carga real de auditd, fapolicyd e USBGuard (não rodam em contêiner).

## Limpeza

Ficaram, e não pude remover porque a VM do Docker está somente leitura: contêineres `beta-deteccao-manager`, `-estacao`, `-identidade`, `-keycloak`, `-atacante`; rede `beta-deteccao-rede`; volume `beta-deteccao-kclog`; imagens `beta-deteccao-manager` (2,15 GB), `-estacao` (298 MB), `-atacante` (551 MB). A imagem `quay.io/keycloak/keycloak:26.4` (718 MB) foi baixada por esta frente. Remover com `IMAGENS=1 sh lab/deteccao/parar.sh`.
