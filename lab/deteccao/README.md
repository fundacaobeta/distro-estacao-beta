# lab/deteccao

Laboratório da spec `seguranca/deteccao-e-resposta`: Wazuh 4.14.11 (manager sem indexador) e Wazuh 5.0.0 (indexador e manager, em `wazuh5/`), uma estação Debian 13 e um servidor de identidade com agente, Keycloak 26.4, um atacante e a lista fechada de resposta ativa. Dono da spec: `seguranca/deteccao-e-resposta` (tarefas T1, T3, T5, T6, T8 e, em parte, T4).

**Estado (17/12/2026, rodada 5):** a lista fechada ficou fechada de verdade (4.14.11: `restart-wazuh0` e `restart-ossec0` recusados, `firewall-drop600` funciona). O Wazuh 5.0.0 rodou em contêiner com indexador, manager e um agente Debian 13, sem saída para a internet e com telemetria e CTI desligadas. As regras da Beta foram portadas para YAML e Sigma (`estacao/politicas/eventos/wazuh5/`) e dispararam em fapolicyd, binário em `/tmp`, sudoers, sudo negado, SSH, antivírus e Keycloak. O `block-ip` dispara por monitor de achado. Detalhes, números e limites: [ESTUDO.md](ESTUDO.md), seção "Rodada 5".

| Arquivo | Função |
|---|---|
| `subir.sh`, `parar.sh` | Sobem e removem o laboratório (prefixo `beta-deteccao-`). `parar.sh` remove só contêineres, redes e volume; imagens com `IMAGENS=1`. |
| `imagens/` | Dockerfiles de manager, estação, atacante, CrowdSec e fail2ban, e as entradas dos contêineres. |
| `wazuh/beta-deteccao_decoders.xml`, `beta-deteccao_rules.xml` | Decoder do Keycloak e regras 100600 a 100611. Os decoders e regras de `estacao/politicas/eventos/wazuh/` são copiados para o manager sem alteração. |
| `wazuh/agente-*.conf` | Trechos do `ossec.conf` dos agentes. |
| `acoes/acoes-resposta.yaml`, `aplicar-manager.sh` | Lista fechada de resposta ativa e o script que apaga do `ossec.conf` qualquer outro comando. |
| `acoes/fechar-ar.sh` | 4.x: deixa no `shared/ar.conf` do manager só o que está na lista. `subir.sh` o deixa vigiando (o manager recria o arquivo a cada início). |
| `acoes/beta-nft-drop.sh` | Mitigação proposta: resposta que põe o IP num conjunto nftables com `timeout` no kernel; sobrevive ao reinício do agente. |
| `wazuh5/subir.sh`, `parar.sh` | Sobem e removem o laboratório 5.0 (prefixo `beta-deteccao5-`; limite do servidor 4608m; token de inscrição em `/tmp`). |
| `wazuh5/Dockerfile.*`, `entrada-*.sh` | Servidor (indexador + manager, sem systemd) e estação com agente 5.0. A entrada do servidor desliga telemetria, CTI e o detector de vulnerabilidades. |
| `wazuh5/ataques5.sh`, `achado-apos.py` | Casos de ataque na 5.0 e o tempo até o achado ficar consultável. |
| `wazuh5/resposta5.py` | 5.x: apaga do indexador toda configuração de resposta ativa fora da lista e cria o monitor de cada ação. |
| `ataques/rodar.sh`, `alerta-apos.py` | Um caso de ataque por chamada; imprime o tempo até cada alerta esperado. |
| `ataques/t6.sh` | T6: bloqueio por `firewall-drop`, expiração em 600 s e recusa fora da lista (cerca de 12 min). `t6.sh lista` roda só a recusa (20 s) e sai com erro se `restart-wazuh0`, `restart-ossec0` ou outra ação fora da lista for aceita. |
| `ataques/bloqueio-local.sh` | CrowdSec (bouncer nftables, só local) ou fail2ban contra força bruta SSH, em rede `--internal`; mede tempo e RAM. |
| `licencas.tsv` | Fonte (URL raw) e sha256 do arquivo de licença lido para T8. |
| `testar.sh` | Estático por padrão (inclui `fechar-ar.sh` contra um `ar.conf` de exemplo). `BETA_COM_DOCKER=1` roda os casos 4.x. |

A senha do SSH e do admin do Keycloak é gerada em `subir.sh` e gravada em `/tmp/beta-deteccao-senha-ssh` (fora do repositório).
