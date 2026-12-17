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

**Indexador não subiu (rodadas 1 a 4, série 4.14).** O manager roda sem Wazuh Indexer. Na rodada 5 o Wazuh 5.0 subiu com indexador, ver abaixo. Os alertas ficam em `alerts.json` e `alerts.log`. O `indexer-connector` do manager registra `Failed to sync agent: No available server` em loop, sem efeito sobre os alertas. Indexador e painel não foram tentados: o limite de disco, ver "Interrupção".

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

Os três itens que a rodada 3 deixou sem prova (força bruta SSH, T6 e CrowdSec) foram provados na rodada 4, abaixo.

## Rodada 4 (17/12, laboratório no ar desde a rodada 3)

Relógio único da VM do Docker (UTC). Cada resultado está em `resultados/`. Wazuh em uso: **manager e agentes 4.14.11** (`wazuh-control info` do manager e pacote `wazuh-agent=4.14.11-1`).

### 1. Força bruta SSH contra a estação: provado

`ataques/rodar.sh ssh` (hydra, 24 senhas erradas, 4 threads, do contêiner atacante). Fonte: `resultados/ssh-forca-bruta.txt` e `resultados/t6-resposta-ativa.txt`.

| Regra | Nível | Tempo até o alerta (s) | Descrição |
|---|---|---|---|
| 5551 | 10 | 0,84 | PAM: várias falhas de login em pouco tempo |
| 5760 | 5 | 2,43 | sshd: autenticação falhou |
| 5763 | 10 | 4,45 | sshd: força bruta |

Uma segunda execução (`t6.sh`) deu o 5763 em até 3,4 s (o início foi medido em segundos inteiros). A regra 5763 é do conjunto padrão do Wazuh, não da Beta.

### 2. T6, resposta ativa: provado, com um furo na lista fechada

Fonte: `resultados/t6-resposta-ativa.txt` (roda com `sh ataques/t6.sh`, cerca de 12 min).

- **Dispara e bloqueia.** O alerta 5763 às 03:36:59 fez o `firewall-drop` rodar no agente na mesma hora (`active-responses.log` do agente: Starting, `command":"add"`, Ended, às 03:36:59). A estação passou a ter `-A INPUT -s 172.22.0.6/32 -j DROP`. O manager registrou o alerta 651 ("Host Blocked by firewall-drop") às 03:37:01. Uma sonda no atacante testou a porta 22 a cada segundo: ela abria até o início do ataque e ficou sem resposta a partir de t+5 s (`ssh: connect ... Connection timed out`). O hydra, que tinha 24 tentativas, parou de progredir.
- **Expira no tempo configurado.** O `delete` do agente veio às 03:47:00, 601 s depois do `add` (configurado: 600 s). O alerta 652 ("Host Unblocked") saiu às 03:47:02. A sonda voltou a ver a porta aberta em t+604 s e o `ssh` seguinte respondeu `Permission denied`, ou seja, chegou ao sshd. O bloqueio manual de `203.0.113.9` (`agent_control`) também durou 601 s (03:37:49 a 03:47:50).
- **Fora da lista é recusado.** O manager responde `** Selected active response does not exist.` para `disable-account0`, `host-deny0`, `route-null0`, `netsh0` e `firewall-drop0`. Depois das cinco recusas, o `active-responses.log` do agente ganhou 0 linhas e o `iptables` não tem o IP de teste. `agent_control -L` lista só `firewall-drop600`. Dentro da lista, `-f firewall-drop600` executa. Pelo log do manager não dá para provar a recusa: o `ossec.log` do manager não registra nada nesse caso. A prova é a saída do `agent_control`, o `ar.conf` e o log do agente sem linha nova.

**Achados que mudam o desenho:**
1. **A lista fechada não é fechada.** O manager mantém no `shared/ar.conf` as respostas internas `restart-wazuh0` e `restart-ossec0`, que `aplicar-manager.sh` não remove (ele só apaga `<command>` do `ossec.conf`). `agent_control -b ... -f restart-wazuh0 -u 001` foi aceito e **reiniciou o agente** (`resultados/t6-restart-wazuh-furo.txt`). O efeito é só reiniciar o agente, mas contraria o CA6. Proposta, não testada: tirar `restart-wazuh`, `restart-ossec.sh` e `restart.sh` de `active-response/bin` na imagem do agente. Não testei se isso quebra o reinício que o próprio Wazuh faz ao aplicar configuração centralizada.
2. **Reiniciar o agente remove os bloqueios.** O desligamento do `wazuh-execd` desfaz as respostas ativas ("Deleting responses"). O bloqueio da força bruta SSH da primeira execução sumiu assim, 3 min depois, e não aos 600 s.
3. **O nome da resposta é `firewall-drop600`** (comando + tempo), não `firewall-drop0`. `acoes-resposta.yaml` foi corrigido. O `agent_control` não tem comando de remoção antecipada.
4. **A recusa não deixa registro no manager.** O requisito de registro (ator, alvo, ação, autorização, resultado) só vale para o que executa (651 e 652 e o `active-responses.log`). Quem tentou uma ação fora da lista não fica gravado. Precisa de um registro na camada que chama a API ou o `agent_control`.

### 3. CrowdSec com bouncer nftables, só local, e fail2ban: provado

Fonte: `resultados/crowdsec-local.txt`, `fail2ban-local.txt`, `bloqueio-local-repeticoes.txt`, `crowdsec-local-ip-privado.txt`. Roda com `sh ataques/bloqueio-local.sh crowdsec` (ou `fail2ban`).

**Versões:** CrowdSec 1.8.3, `crowdsec-firewall-bouncer-nftables` 0.0.38 (pacotes do repositório oficial `packagecloud.io/crowdsec`, arm64), fail2ban 1.1.0 (Debian 13). Mesmo sshd, mesmo atacante (hydra, 24 senhas erradas, 4 threads), mesmo `nftables`.

**Nada sai.** O alvo roda numa rede Docker `--internal` (`beta-deteccao-isolada`, sem gateway). Dentro dele: a única rota é a da própria sub-rede, `api.crowdsec.net` não resolve e `connect` a `1.1.1.1:443` dá `Network is unreachable`. Além disso, o `config.yaml` não tem o bloco `online_client`, não há `online_api_credentials.yaml`, `cscli capi status` responde "no configuration for Central API" e o log do motor diz "push and pull to Central API disabled". Limite: não capturei tráfego no host; a prova é a rede sem rota mais a configuração. A **imagem foi construída com rede** (pacotes do packagecloud e do Debian, índice do hub); o postinst não imprimiu inscrição na CAPI (só "added to the local API"), e o arquivo de credenciais online é apagado na imagem. O contêiner nunca teve rede para fora.

| | CrowdSec 1.8.3 + bouncer | fail2ban 1.1.0 |
|---|---|---|
| Tempo do início do hydra até o IP estar no nftables | 3,92; 4,72; 4,74 s (3 execuções) | 5,60; 5,63; 5,86; 6,19 s (4 execuções) |
| RAM (RSS dos processos, em repouso) | `crowdsec` 171 MiB + bouncer 19 MiB = **190 MiB** | `fail2ban-server` 19 MiB |
| RAM do contêiner (`docker stats`, repouso e depois do ataque) | 123 e 135 MiB (inclui sshd e rsyslog) | 15 e 28 MiB |
| Duração do bloqueio (padrão) | 4 h (perfil padrão); lista `ban` no `cscli decisions` | 10 min (configurado por mim) |
| Resultado para o atacante | `Connection timed out` (DROP) | `Connection refused` (reject do `nftables`) |
| Cenários | `ssh-bf` e `ssh-slow-bf` dispararam juntos | um filtro, `maxretry=5` |

Leitura: o fail2ban custa cerca de um décimo da RAM e bloqueia em tempo da mesma ordem (a diferença de 1 a 2 s vem do `backend = polling`, que lê o log a cada segundo, e não da detecção). O CrowdSec traz cenários prontos e a lista de decisões, que só valem a pena se a Beta usar mais do que SSH.

**Achado:** o CrowdSec **ignora IPs privados** por padrão (parser `crowdsecurity/whitelists`, ver `resultados/crowdsec-local-ip-privado.txt`: 90 linhas lidas e 90 "whitelisted", nenhum bloqueio). Uma força bruta vinda de dentro da prefeitura (10.x, 172.16.x, 192.168.x) não é banida sem mudar essa regra, e a Beta quer detectar justamente o ataque interno. O teste usou a faixa 198.51.100.0/24 (documentação) para contornar. O fail2ban não tem essa lista por padrão.

**Licença, conferida na fonte hoje:** CrowdSec (motor) **MIT**, `cs-firewall-bouncer` **MIT**, hub de cenários **MIT**; o sha256 dos três `LICENSE` está em `licencas.tsv` e coincide com o de hoje. Os pacotes `.deb` não trazem `/usr/share/doc/*/copyright` (o diretório está vazio). A lista comunitária da CAPI tem termos próprios e não foi lida; não é usada no modo local.

### 4. Wazuh 5.x: o que muda (notas da 5.0.0, 15/12/2026; versão não trocada)

Fonte: https://documentation.wazuh.com/current/release-notes/release-5-0-0.html (lido em 17/12/2026). A 4.14.11 (25/11/2026) é a última 4.x das notas. **Não instalei nem testei a 5.x**; o que segue vem só das notas.

**Regras e decoders da Beta:**
- Os decoders e regras 4.x **não são carregados**: "Custom 4.x decoders and rules are not loaded and must be rewritten for the new format". O motor novo (`wazuh-manager-analysisd`, o "Engine") usa decoders em YAML alinhados ao Wazuh Common Schema (WCS), e a detecção passa para o indexador (Security Analytics, sintaxe parecida com Sigma). Isso atinge `wazuh/beta-deteccao_*.xml` (100600 a 100611) e os de `estacao/politicas/eventos/wazuh/` (100510 a 100576). Conteúdo próprio entra pelos "content spaces" (`draft`, `test`, `custom`, `standard`) por uma API REST, com teste de regra no `logtest`.
- As regras do conjunto padrão que a Beta usa (5551, 5760, 5763, 651, 652, 52500 a 52509 do ClamAV) pertencem ao conteúdo que o Wazuh entrega pela nuvem (CTI), separado da versão da plataforma. As notas **não citam ClamAV nem a regra 5763**. Que as 52500 a 52509 sumiram, como a frente do antivírus viu, é coerente com o ruleset novo, mas isso eu não confirmei no conteúdo da 5.0.
- O manager passa a **exigir o indexador**: o manager envia direto ao indexador (sem Filebeat), os alertas deixam de ficar em `alerts.json` e a detecção roda lá. O arranjo deste laboratório (manager sem indexador, cerca de 470 MiB) **não existe na 5.x**. O piso de RAM muda; precisa ser remedido.
- Resposta ativa: as notas citam o script `block-ip` (macOS e Windows), uma lista de permissões (alvo nunca é o manager nem o loopback), o índice `wazuh-active-responses` e um monitor de "Active Response" no alerting. Não consegui confirmar se existe `firewall-drop` com o mesmo nome, nem se o gatilho continua sendo `<active-response><rules_id>` no manager. `aplicar-manager.sh`, que edita `ossec.conf`, e a lista `acoes-resposta.yaml` precisam ser refeitos para o modelo novo. **Não verificado.**
- Caminhos e configuração: manager em `/var/wazuh-manager`, configuração em `/etc/wazuh-manager`, **sem agente 000**, XML estrito (o manager não inicia com opções removidas, como CIS-CAT, OpenSCAP e Osquery), cluster sempre ligado. Scripts que usam `/var/ossec`, `agent_control` e `agent-auth` do lado do manager mudam; `manage_agents` e `agent-auth` foram removidos. Inscrição de agente passa a ser por HTTPS e por token.
- Compatibilidade: agentes 4.14.x falam com manager 5.x "com capacidades limitadas". A 4.x e a 5.x não se atualizam no lugar: instala-se uma 5.0 nova e migra-se (há `wazuh-migrate-identity.py` para agentes e grupos).

**Custo zero e privacidade (pontos para a ADR de adoção e para T4):**
- A CTI e o conteúdo vêm da **Wazuh Cloud**; o plugin tem um "telemetry ping" que reporta identidade e versão do ambiente à API de CTI. Um tenant sem saída para a internet, ou que não pode enviar isso, precisa de uma forma de desligar ou espelhar o conteúdo. As notas não dizem se o ping desliga. **Não verificado.** `[humano]` encarregado.
- A licença do motor novo (AGPL-3.0 ou posterior) já está na tabela de T8; o dono aceitou a AGPL.

**Recomendação:** manter 4.14.x neste laboratório e não portar regras antes de ler o guia de migração e rodar a 5.x em contêiner (nova frente). Escrever as regras novas já pensando no formato YAML/Sigma, e manter o contrato de eventos (`estacao/politicas/eventos`) independente do motor.

## Rodada 5 (17/12, depois do reinício do Docker)

Relógio único da VM do Docker (UTC). Disco antes: 42 GB livres; depois dos builds e do laboratório 5.0: 16 GB livres. Fontes em `resultados/`.

### 1. Lista fechada na 4.14.11: provado

Fonte: `resultados/t6-lista-fechada.txt` (antes e depois) e `t6-bloqueio-persistente.txt`.

- **Correção.** `acoes/fechar-ar.sh` deixa no `etc/shared/ar.conf` só as linhas cujo comando está em `acoes-resposta.yaml`. Apagar as linhas uma vez não basta: o manager recria o arquivo com as sete linhas a cada início (visto depois de `wazuh-control restart`). Por isso `subir.sh` deixa o script vigiando a cada segundo. No laboratório, o arquivo voltou a uma linha em menos de 8 s depois do reinício do manager. Num manager de produção isso vira uma unidade systemd `.path`; não escrevi nem testei a unidade.
- **Antes** (`t6.sh lista`, sem o script): `restart-wazuh0` e `restart-ossec0` foram aceitos ("Running active response ... on: 001") e o teste saiu com código 2.
- **Depois:** as sete ações fora da lista (`disable-account0`, `host-deny0`, `route-null0`, `netsh0`, `firewall-drop0`, `restart-wazuh0`, `restart-ossec0`) respondem "Selected active response does not exist", o agente ganhou 0 linhas no `active-responses.log` e `agent_control -L` lista só `firewall-drop600`. O teste saiu com código 0. `firewall-drop600` continuou funcionando: `-A INPUT -s 203.0.113.9/32 -j DROP` apareceu na estação às 04:06:16.
- **Achado:** o `restart-ossec0` aceito antes da correção reiniciou o agente, e por alguns segundos o `firewall-drop600` seguinte não deixou regra no `iptables` (o `execd` estava desligando). Com o agente estável, funcionou.
- **T6 agora falha** se qualquer ação fora da lista for aceita (`t6.sh` e `t6.sh lista`); `testar.sh` confere isso sem Docker.

**Risco registrado: reiniciar o agente desfaz os bloqueios.** Provado de novo nesta rodada, nas duas séries: 4.14.11 (`firewall-drop`, `wazuh-control restart` no agente apagou o `DROP` de 203.0.113.9) e 5.0.0 (`block-ip`, o reinício apagou o `DROP` de 172.24.0.4). Mitigação provada em contêiner: `acoes/beta-nft-drop.sh`, uma resposta no protocolo JSON do Wazuh que põe o IP num conjunto nftables com `flags timeout`. A expiração fica no kernel. Resultado: o elemento continuou no conjunto depois do `wazuh-control restart` (expira em 49 s de 90 s) e saiu sozinho depois de 95 s. O script recusa `srcip` que não seja IPv4 literal (testado com `1.2.3.4; reboot`). Na 5.x o campo é `source.ip` e o comando é `enable`/`disable`; o script ainda lê o formato 4.x (`add`/`delete`, `srcip`) e precisa ser adaptado. Não entrou na lista fechada: depende de aprovação. A outra mitigação é o fail2ban, que não depende do agente.

### 2. Wazuh 5.0.0 em contêiner: provado, com limites

Disco antes: 31 GB livres (acima dos 15 GB pedidos). Imagens `beta-deteccao5-servidor` (2,56 GB) e `beta-deteccao5-agente` (301 MB), pacotes oficiais arm64 de `packages.wazuh.com/production/5.x/apt` (5.0.0-1). Sem painel.

**Montagem.** Um contêiner com indexador e manager (os pacotes geram certificados e senhas na instalação, guardados só dentro da imagem local), sem systemd: `wazuh5/entrada-servidor.sh` reproduz as unidades dos pacotes. Agente 5.0 numa estação Debian 13, inscrito por token (`wazuh-manager-authd --create-enrollment-token`, porta 1517). O nome de inscrição repetido é recusado ("Duplicate name"); `subir.sh` apaga o agente antigo pela API.

**Memória.** Com heap de 1 GiB o indexador estourou (`java.lang.OutOfMemoryError: Java heap space`, disjuntor do heap disparado 82 vezes). Com heap de 1,5 GiB e limite de 4,5 GiB ficou estável. Medido com 1 agente, depois dos casos de ataque (`resultados/wazuh5-ram.txt`):

| | RAM |
|---|---|
| Contêiner do servidor (`docker stats`) | 3,29 a 3,52 GiB |
| Indexador: Java (RSS) | 2,8 GiB, heap usado 1,0 de 1,5 GiB |
| Indexador: `wazuh-engine` (motor de validação e logtest) | 183 MiB |
| Manager (soma do RSS dos processos `wazuh-manager-*`, inclusive 7 processos Python da API e do cluster) | cerca de 930 MiB; a soma conta páginas compartilhadas, então o valor real é menor |
| Agente 5.0 na estação (RSS dos processos `wazuh-*`) | cerca de 75 MiB; contêiner inteiro 47 a 49 MiB pelo `docker stats` |

Comparação com a 4.14.11 (rodada 3): manager sem indexador com 391 a 519 MiB. A 5.x multiplica o piso por cerca de sete.

**Disco.** O detector de vulnerabilidades baixou o feed de CVE da CTI e encheu `queue/vd` com **8,7 GB** em cerca de 40 min (o contêiner chegou a 12,2 GB). Isso passou do meu limite de 5 GB. Desliguei o detector (`<vulnerability-detection><enabled>no`) e a entrada do servidor o desliga por padrão. Os dados ficaram dentro do contêiner, que entra na lista de remoção.

**Telemetria e nuvem: desligam, provado.** Fonte: documentação do Content Manager da 5.0 (lida em 17/12/2026) e teste. O ping diário leva o UUID do cluster e a versão. Opções no `opensearch.yml`: `plugins.content_manager.telemetry.enabled: false`, `catalog.update_on_start: false`, `catalog.update_on_schedule: false` e `catalog.update_on_demand: false`. A API de configurações do cluster confirmou `telemetry.enabled false` e `update_on_schedule false`. Depois movi o servidor e o agente para uma rede Docker `--internal` (`beta-deteccao5-isolada`: só a rota da sub-rede, `api.cloud.wazuh.com` não resolve) e reiniciei o indexador. Tudo continuou funcionando: o agente reconectou e todos os casos abaixo deram achado. Limite: não capturei tráfego; a prova é a rede sem rota mais a configuração. O conteúdo padrão já baixado (511 decoders, 636 regras) foi baixado com rede, antes do corte. O painel, que não instalei, consulta novas versões mesmo com o ping desligado (documentação).

**Porte das regras.** Conteúdo em `estacao/politicas/eventos/wazuh5/`: decoders YAML, regras Sigma (JSON), `publicar.py` (reinicia o espaço draft, cria integrações, decoders e regras, define a raiz, promove draft para test e test para custom e cria os detectores) e `testar5.sh`. As versões 4.x continuam onde estavam.

| Regra 4.x | Na 5.x | Como |
|---|---|---|
| 100510 fapolicyd negou | `Beta: fapolicyd negou ...` (high) | decoder próprio `beta-fapolicyd` |
| 100531 sudo negado | `Beta: sudo negado` (high) | decoder padrão `system-auth` |
| 100610 binário novo em área de usuário | `Beta: arquivo executável novo ...` (high) | decoder padrão `wazuh-fim` |
| 100611 sudoers alterado | `Beta: sudoers alterado` (critical) | idem |
| 5760 falha de SSH | `Beta: falha de autenticação no ssh` (low) | `system-auth` |
| 5763 força bruta SSH, 100602 Keycloak | **não portadas** | agregação falhou, ver abaixo |
| 100601 login recusado no Keycloak | `Beta: login recusado no Keycloak` (medium) | decoder próprio `beta-keycloak` |
| 100582 a 100584 antivírus | três regras `Beta: antivirus ...` | decoders próprios `beta-av` e `beta-av-jsonl` |

`testar5.sh` (logtest do espaço test): 12 casos, 0 falhas (`resultados/wazuh5-logtest.txt`), inclusive dois negativos. Um negativo achou um erro meu: o decoder marcava `allow_log` do fapolicyd como negação; corrigido.

**Achados do porte:**
- **Agregação não funciona na 5.0.** A regra Sigma com `condition: selecao | count() by source.ip >= 5` foi recusada ao criar (erro 500, `AggregationItem.getAggField() is null`). Com `count(user.name) by source.ip` foi aceita, mas o detector não pôde ser criado (`fieldMappings is null`). Fica em `wazuh5/experimentos/` e `validar_wazuh5.py` recusa agregação. Sem isso, não há equivalente das regras de frequência (5763, 100511, 100575, 100585, 100602).
- **OpenSSH 10 do Debian 13** registra a falha como `sshd-session`, não `sshd`. A primeira versão da regra não casava o ataque real.
- **Regex sobre lista** (`file.mode|re`) passou no logtest, mas não gerou achado no detector; trocado por `startswith` no caminho. Não investiguei a causa.
- **Um detector que usa regras do espaço custom bloqueia a promoção que as remove.** `publicar.py` apaga os detectores antes e os recria no fim.
- **O decoder de ClamAV existe na 5.0** (`clamav-scan-syslog`, para o log do `clamd`), mas o conteúdo padrão não traz nenhuma regra de ClamAV. As regras da Beta cobrem o evento do `beta-av-evento`, não o log do `clamd`.

**Casos de ataque na 5.0** (`wazuh5/ataques5.sh`, `resultados/wazuh5-casos.txt`). "Achado" é o momento em que o achado ficou consultável no índice `wazuh-findings-v5-*`; "evento" é o `@timestamp` do evento indexado. O detector roda a cada 1 minuto (mínimo).

| Caso | Achado (s) | Evento (s) | Observação |
|---|---|---|---|
| fapolicyd (simulado por `logger`) | 28,8 e 33,0 | 9,0 a 10,0 | |
| binário em `/tmp` | 59,8 e 60,3 | 1,2 a 6,0 | |
| sudoers | 22,8 a 60,3 | 0,9 a 6,2 | |
| sudo negado (real) | 59,8 e 59,9 | 5,8 a 11,1 | |
| SSH, hydra com 24 senhas (real) | 31,7 e 72,6 | 14,2 e 27,7 | só a regra de falha única |
| antivírus (simulado por `logger -t beta-av`) | 39,7 | 6,1 | |
| Keycloak (linha escrita no log) | 45,4 | 7,0 | |

Na 4.14.11 os mesmos casos davam alerta em 0,1 a 4,5 s. Na 5.0 o piso é o intervalo do detector.

**Resposta ativa na 5.0: dispara por achado, provado.** Não existe mais `firewall-drop` nem `<active-response><rules_id>` no manager. O caminho é: configuração de resposta ativa no indexador (`config_type: active_response`, `block-ip`, `stateful`, 600 s), monitor `active_response_monitor` sobre o índice de achados, com consulta pelo título da regra (`wazuh.rule.title`), e o manager manda o comando ao agente. Resultados:
- A linha de falha de SSH de 198.51.100.77 virou `DROP` no `iptables` da estação 81 s depois. O `disable` veio 601 s depois do `enable` (05:04:09 e 05:14:10).
- Hydra real: `DROP` de 172.24.0.4 em 47 s; o `ssh` seguinte deu `Connection timed out`. Com o monitor recriado por `resposta5.py`: 129 s.
- O monitor dispara em **cada** achado. Com a regra de falha única, um erro de senha bloqueia o IP. Em produção o monitor precisa olhar só a regra agregada (que não funciona na 5.0, acima).
- **Lista fechada na 5.x.** O agente 5.0 traz só `block-ip` e `disable-account` em `active-response/bin`; as respostas de reinício saíram do módulo (documentação de migração). Quem cria uma configuração de resposta é quem tem acesso à API de notificações do indexador. Criei uma configuração intrusa (`disable-account`, todos os agentes) e `wazuh5/resposta5.py` a apagou, deixando só `beta-bloquear-ip` (`resultados/wazuh5-lista-fechada.txt`). Proposta, não testada: tirar `disable-account` do pacote do agente até ela entrar na lista.
- Limite: o monitor de documento não aceita padrão de índice (`wazuh-findings-v5-*`); é preciso nomear o índice de cada categoria.

### 3. Regras de ClamAV (`beta-av`): provado

- **4.x** em `estacao/politicas/eventos/wazuh/`: decoder `beta-av` (linha do journal ou do syslog) e regras 100580 e 100581 (pais, nível 0), 100582 quarentena (10), 100583 só registrado (10), 100584 falha da quarentena (12) e 100585 três detecções em 10 min (12). O JSONL sem journald usa o decoder nativo `json`, com os mesmos nomes de campo. A coleta entrou em `ossec-localfile.conf` (journal `beta-av` e `/var/log/beta-av.jsonl`) e em `rsyslog/10-beta-eventos.conf`. `wazuh-logtest-legacy` 4.14.11 (`rodar_logtest.py`, imagem `beta-eventos-wazuh`): todas as amostras deram a regra e o nível esperados, inclusive as 5 do antivírus e a frequência. A amostra JSONL é a saída real do `beta-av-evento` (caminho JSONL), com o caminho do arquivo trocado; a linha de syslog é "fonte" (formato lido no script).
- **Achado:** com `if_matched_group`, `frequency="3"` disparou na 2ª detecção. `frequency="4"` dispara na 3ª; ficou assim, com comentário.
- **5.x:** decoders `beta-av` e `beta-av-jsonl` e três regras Sigma; logtest e caso ao vivo acima.

### O que não rodou nesta rodada

- Painel do Wazuh 5.0 e T5 (isolamento por tenant) na 5.x.
- Agente 4.14 contra manager 5.0 ("capacidades limitadas" nas notas).
- Unidade systemd `.path` do `fechar-ar.sh` e adaptação do `beta-nft-drop.sh` ao formato 5.x.
- Captura de tráfego para provar que não sai nada além da configuração; licença do repositório do Wazuh Indexer.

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
- T6: o `aplicar-manager.sh` apaga do `ossec.conf` todos os comandos de resposta ativa que não estão em `acoes-resposta.yaml` (hoje só `firewall-drop`, expira em 600 s). A prova pretendida: `agent_control -b 203.0.113.9 -f firewall-drop0 -u 001` executa; `-f disable-account0` e `-f host-deny0` são recusados pelo manager. Executado na rodada 4, ver acima (a recusa é de `firewall-drop0`, o nome certo é `firewall-drop600`).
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
| CrowdSec (motor) | a confirmar | **MIT** (relido na rodada 4, mesmo sha256) | Pacote `.deb` sem arquivo de copyright. |
| `cs-firewall-bouncer` | — | **MIT** | Sem pendência. |
| Hub do CrowdSec (cenários e parsers) | — | **MIT** (rodada 4) | Lista comunitária da CAPI: termos não lidos, não usada. |
| Suricata | GPL-2.0 | **GPL-2.0** | Sem pendência. |
| auditd (audit-userspace) | GPL-2.0 | **GPL-2.0** (COPYING; as bibliotecas do mesmo projeto costumam ser LGPL, não lido) | Sem pendência para o daemon. |
| OpenSearch | Apache-2.0 | **Apache-2.0** | Sem pendência. |
| Elasticsearch | AGPL (opção) | Padrão: **trilicença** AGPL-3.0-only, SSPL v1 e Elastic License 2.0; `x-pack` só Elastic License 2.0 | A opção AGPL cobre o núcleo; x-pack não entra. |
| Wazuh 4.14.11 | GPL-2.0 | **GPL-2.0** com exceção de ligação a OpenSSL (tag `v4.14.11`) | **Achado:** a ramo `main` (série 5) passa o motor `src/engine/` para **AGPL-3.0 ou posterior** e dá licença dupla GPL-2.0/AGPL a bibliotecas compartilhadas. Fixar a versão 4.14 e reler a licença a cada salto de série. |
| Wazuh Indexer | — | repositório `wazuh/wazuh-indexer`: `LICENSE` não encontrado no ramo `main` (404) | **Não verificado.** Baseado em OpenSearch (Apache-2.0); conferir o repositório e o pacote. |

Pendência restante em T8: licença do Wazuh Indexer, drivers do Falco e o "ou posterior" do AIDE.

## CrowdSec e privacidade (insumo para T4, não substitui a revisão do encarregado)

Documentação oficial da Central API (https://docs.crowdsec.net/docs/next/central_api/intro, lida em 2026-12-17): o motor envia "signal meta-data" a cada alerta, **a menos que se desligue**, e informa a lista de cenários habilitados no login para receber a lista comunitária. Ou seja: receber a lista comunitária implica falar com a API central e informar cenários. Modo só local (sem inscrição na CAPI): testado na rodada 4, sem rede para fora e sem enviar nada, ver acima. fail2ban (GPL-2.0, local, sem chamada externa) não tem esse ponto. No modo local não há chamada externa em runtime, mas o CrowdSec gasta cerca de dez vezes a RAM do fail2ban e ignora IPs privados por padrão. Em P a regra segura continua sendo fail2ban até T4 ser concluída. `[humano]` encarregado.

## Ajustes sugeridos às specs

Na rodada 5 entraram na spec, no plano e na ADR `seguranca/wazuh-5-agpl`: licenças (item 1), fail2ban e CrowdSec (6), lista fechada (4 e 5) e consequências da 5.x (7). Os itens abaixo ficam como histórico.

1. `seguranca/deteccao-e-resposta/plan.md` §2: trocar "não verificado" pelas licenças acima; acrescentar a nota sobre a série 5 do Wazuh (AGPL no motor) e fixar a série 4.14.
2. Mesmo plano: o "agente Wazuh" do pacote `estacao-beta-seguranca` custa cerca de 30 MiB de RAM em repouso (agente com rsyslog e sshd); o manager sem indexador, cerca de 470 MiB com dois agentes. Usar como piso de P.
3. `estacao/politicas/eventos`: o decoder do Keycloak não existe lá; está aqui (`wazuh/beta-deteccao_decoders.xml`). Se o contrato de identidade fixar o formato do log, mover para o domínio dono.
4. O `ossec.conf` padrão do Wazuh define sete comandos de resposta ativa (`disable-account`, `restart-wazuh`, `host-deny`, `route-null`, `netsh`...). A lista fechada (CA6) exige apagar os não listados; `acoes/aplicar-manager.sh` faz isso.

5. `seguranca/deteccao-e-resposta` (R12, R13, CA6): a lista fechada precisa tratar `restart-wazuh0` e `restart-ossec0`, e registrar também as ações recusadas (o manager não registra). O nome da resposta é `firewall-drop600`. Reiniciar o agente remove os bloqueios.
6. Mesma spec: o CrowdSec ignora IPs privados por padrão; se ele entrar, a regra de whitelist precisa ser decidida. Medidas para o plano: CrowdSec 190 MiB de RSS contra 19 MiB do fail2ban, bloqueio em 4 a 5 s nos dois.
7. Mesma spec e ADR de versão do Wazuh: registrar que a 5.0 não carrega regras 4.x e exige indexador; tarefa nova para rodar a 5.x em contêiner e portar o conteúdo.

## Itens `[humano]`

- Encarregado: privacidade do CrowdSec (T4, T24), o que ainda sai da Wazuh 5.x com telemetria e CTI desligadas (o painel consulta versões) e se o feed de CVE pode vir de espelho.
- Dono: aprovar `beta-nft-drop.sh` (bloqueio que sobrevive ao reinício do agente) na lista fechada no lugar de `firewall-drop` e `block-ip`.
- Dono: aceitar o piso de RAM da 5.x (cerca de 3,5 GiB com indexador para um agente) no consórcio do porte P.
- Carga real de auditd, fapolicyd e USBGuard (não rodam em contêiner).

## Limpeza

Fim da rodada 5. Removidos por esta rodada: os contêineres `beta-deteccao-keycloak`, `-identidade` e `-atacante` (4.x) e o volume `beta-deteccao-kclog`, recriados por `subir.sh`. Contêineres parados no fim: `beta-deteccao-manager`, `beta-deteccao-estacao` (4.x), `beta-deteccao5-servidor`, `beta-deteccao5-estacao` e `beta-deteccao5-atacante`. Proposta de remoção, aguardando aprovação da lista:

| Recurso | Tamanho | Motivo |
|---|---|---|
| contêiner `beta-deteccao5-servidor` (parado) | 12,2 GB de camada gravável (8,7 GB são o feed de CVE) | recriável por `wazuh5/subir.sh`; é o maior consumo de disco |
| contêineres `beta-deteccao5-estacao` e `beta-deteccao5-atacante` (parados) | 4 MB e 12 kB | recriáveis |
| contêineres `beta-deteccao-manager` e `beta-deteccao-estacao` (4.x, parados) | não medido | recriáveis por `subir.sh` |
| redes `beta-deteccao-rede` e `beta-deteccao5-isolada` | — | recriáveis |
| imagem `beta-deteccao5-servidor` | 2,56 GB | reconstruível por `wazuh5/subir.sh` |
| imagem `beta-deteccao5-agente` | 301 MB | reconstruível |
| imagens `beta-deteccao-manager`, `-crowdsec`, `-atacante`, `-estacao`, `-fail2ban` | 2,15 GB, 792 MB, 551 MB, 298 MB, 260 MB | reconstruíveis por `subir.sh` |
| imagem `quay.io/keycloak/keycloak:26.4` | 718 MB | baixada por esta frente |
| token de inscrição `/tmp/beta-deteccao5-token` e senha `/tmp/beta-deteccao-senha-ssh` | < 1 kB | segredos de laboratório fora do repositório |

Comandos: `sh lab/deteccao/parar.sh` e `sh lab/deteccao/wazuh5/parar.sh` (contêineres, redes e token); com `IMAGENS=1`, também as imagens. A imagem `beta-eventos-wazuh` (2,23 GB) foi usada para o logtest 4.x, mas é da frente de eventos e fica.
