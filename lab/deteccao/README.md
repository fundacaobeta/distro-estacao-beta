# lab/deteccao

Laboratório da spec `seguranca/deteccao-e-resposta`: Wazuh (manager sem indexador), uma estação Debian 13 e um servidor de identidade com agente, Keycloak 26.4, um atacante e a lista fechada de resposta ativa. Dono da spec: `seguranca/deteccao-e-resposta` (tarefas T1, T3, T5, T6, T8 e, em parte, T4).

**Estado (17/12/2026, rodada 4):** provados T1, T3 (nove casos, incluindo força bruta SSH), T6 (resposta ativa), T8, e CrowdSec local contra fail2ban. T5 é só documentação. Wazuh em uso: 4.14.11; a 5.0 foi lida nas notas, não instalada. Achados que mudam o desenho (lista fechada com furo, CrowdSec ignora IPs privados, 5.x exige indexador e reescrita das regras) estão em [ESTUDO.md](ESTUDO.md), seção "Rodada 4".

| Arquivo | Função |
|---|---|
| `subir.sh`, `parar.sh` | Sobem e removem o laboratório (prefixo `beta-deteccao-`). `parar.sh` remove só contêineres, redes e volume; imagens com `IMAGENS=1`. |
| `imagens/` | Dockerfiles de manager, estação, atacante, CrowdSec e fail2ban, e as entradas dos contêineres. |
| `wazuh/beta-deteccao_decoders.xml`, `beta-deteccao_rules.xml` | Decoder do Keycloak e regras 100600 a 100611. Os decoders e regras de `estacao/politicas/eventos/wazuh/` são copiados para o manager sem alteração. |
| `wazuh/agente-*.conf` | Trechos do `ossec.conf` dos agentes. |
| `acoes/acoes-resposta.yaml`, `aplicar-manager.sh` | Lista fechada de resposta ativa e o script que apaga do `ossec.conf` qualquer outro comando. |
| `ataques/rodar.sh`, `alerta-apos.py` | Um caso de ataque por chamada; imprime o tempo até cada alerta esperado. |
| `ataques/t6.sh` | T6: bloqueio por `firewall-drop`, expiração em 600 s e recusa fora da lista (cerca de 12 min). |
| `ataques/bloqueio-local.sh` | CrowdSec (bouncer nftables, só local) ou fail2ban contra força bruta SSH, em rede `--internal`; mede tempo e RAM. |
| `licencas.tsv` | Fonte (URL raw) e sha256 do arquivo de licença lido para T8. |
| `testar.sh` | Estático por padrão. `BETA_COM_DOCKER=1` roda tudo. |

A senha do SSH e do admin do Keycloak é gerada em `subir.sh` e gravada em `/tmp/beta-deteccao-senha-ssh` (fora do repositório).
