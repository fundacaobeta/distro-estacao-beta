# lab/deteccao

Laboratório da spec `seguranca/deteccao-e-resposta`: Wazuh (manager sem indexador), uma estação Debian 13 e um servidor de identidade com agente, Keycloak 26.4, um atacante e a lista fechada de resposta ativa. Dono da spec: `seguranca/deteccao-e-resposta` (tarefas T1, T3, T5, T6, T8 e, em parte, T4).

**Estado desta entrega: parcial.** O disco do Mac encheu durante a execução e o Docker Desktop passou o sistema de arquivos da VM para somente leitura. Só T1 e T8 têm prova. Ver [ESTUDO.md](ESTUDO.md), seção "O que foi provado".

| Arquivo | Função |
|---|---|
| `subir.sh`, `parar.sh` | Sobem e removem o laboratório (prefixo `beta-deteccao-`). `parar.sh` remove só contêineres, rede e volume; imagens com `IMAGENS=1`. |
| `imagens/` | Dockerfiles de manager, estação, atacante e CrowdSec, e a entrada da estação. |
| `wazuh/beta-deteccao_decoders.xml`, `beta-deteccao_rules.xml` | Decoder do Keycloak e regras 100600 a 100611. Os decoders e regras de `estacao/politicas/eventos/wazuh/` são copiados para o manager sem alteração. |
| `wazuh/agente-*.conf` | Trechos do `ossec.conf` dos agentes. |
| `acoes/acoes-resposta.yaml`, `aplicar-manager.sh` | Lista fechada de resposta ativa e o script que apaga do `ossec.conf` qualquer outro comando. |
| `ataques/rodar.sh`, `alerta-apos.py` | Um caso de ataque por chamada; imprime o tempo até cada alerta esperado. |
| `licencas.tsv` | Fonte (URL raw) e sha256 do arquivo de licença lido para T8. |
| `testar.sh` | Estático por padrão. `BETA_COM_DOCKER=1` roda tudo. |

A senha do SSH e do admin do Keycloak é gerada em `subir.sh` e gravada em `/tmp/beta-deteccao-senha-ssh` (fora do repositório).
