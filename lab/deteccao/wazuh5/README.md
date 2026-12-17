# lab/deteccao/wazuh5

Laboratório do Wazuh 5.0 da spec `seguranca/deteccao-e-resposta`. Um contêiner roda o indexador e o manager, sem systemd e sem painel. Outro contêiner é uma estação Debian 13 com o agente 5.0. Um terceiro é o atacante, com o cliente ssh. Prefixo `beta-deteccao5-`. Resultados e limites: [../ESTUDO.md](../ESTUDO.md), rodadas 5, 6 e 7.

**Estado (rodada 7):**
- A força bruta funciona por agregação: um monitor do Alerting conta os achados por IP e chama a resposta ativa.
- 1 e 2 falhas não bloqueiam e 8 bloqueiam, no SSH real e no Keycloak simulado.
- O `beta-nft-drop` sobrevive ao reinício do agente e expira sozinho.
- Uma ação ou um monitor de resposta fora da lista é apagado e registrado em `beta-resposta-auditoria`.
- A resposta da lista é o `beta-nft-drop` (T34). O `block-ip` está fora da lista: a configuração é apagada e a recusa fica em `beta-resposta-auditoria`.
- Detector e monitor rodam a cada 20 s e o polling do manager fica no padrão de 30 s (T36). O `cluster.json` não é remendado. Medido na rodada 7: de 47,7 a 91,0 s da última falha até o bloqueio (6 medidas, mediana 61,7 s).

| Arquivo | Função |
|---|---|
| `subir.sh`, `parar.sh` | Sobem o servidor, a estação e o atacante; `parar.sh` remove os contêineres (imagens com `IMAGENS=1`). O token de inscrição fica em `/tmp`. |
| `Dockerfile.servidor`, `entrada-servidor.sh` | Indexador e manager. Desligam a telemetria e a busca na CTI e carregam o conteúdo empacotado sem rede (`update?offline=true`). O detector de vulnerabilidades fica desligado (`BETA_VULN=0`). Ajustes de memória: `/etc/beta-heap` e `/etc/beta-jvm` dentro do contêiner. `BETA_AR_POLLING=N` remenda o polling do pacote, só para medição; não usar fora do laboratório. |
| `Dockerfile.agente`, `entrada-agente.sh` | Estação com rsyslog, sshd e agente. Instala `../acoes/beta-nft-drop.sh` e `beta-nft-drop.conf` (`BETA_NFT_EXPIRA`, padrão 600). Desliga o `PerSourcePenalties` do OpenSSH 10 (`BETA_SSHD_PENALIDADES=1` mantém o padrão). |
| `resposta5.py` | Lista fechada no indexador, lida de `../acoes/acoes-resposta.yaml`: uma configuração de resposta e um monitor de agregação por gatilho. Apaga o resto e registra cada remoção. Opções: `--vigiar S` (repete a cada S segundos) e `--intervalo S` (só para medir). |
| `desligar-detectores-padrao.py` | Desliga os detectores pré-empacotados (deixa os `beta-*`) para o indexador caber na VM. |
| `forca-bruta5.sh` | `ssh` ou `keycloak` com N falhas. Imprime quando o primeiro achado fica consultável e quando o IP é bloqueado. |
| `ataques5.sh`, `achado-apos.py` | Casos de ataque da rodada 5 e o tempo até o achado. |
| `testar.sh` | Teste estático: sintaxe, `beta-nft-drop` (formatos, prazo, recusas, stdin aberto) e regras da lista 5.x. `BETA_COM_DOCKER=1` roda 1, 2 e 8 falhas ao vivo. |
| `resultados/rodada6-*.txt`, `rodada7-*` | Saídas das rodadas 6 e 7. |

Uso (laboratório):

```sh
sh lab/deteccao/wazuh5/subir.sh
sh estacao/politicas/eventos/wazuh5/publicar.sh
docker cp lab/deteccao/wazuh5/resposta5.py beta-deteccao5-servidor:/tmp/
docker cp lab/deteccao/acoes/acoes-resposta.yaml beta-deteccao5-servidor:/tmp/
docker exec beta-deteccao5-servidor python3 /tmp/resposta5.py /tmp/acoes-resposta.yaml
sh lab/deteccao/wazuh5/forca-bruta5.sh ssh 8
```

Com pouca RAM livre na VM do Docker (menos de cerca de 2,5 GiB), o OOM da VM mata o indexador. Veja a rodada 6 do ESTUDO para os ajustes que deixaram o laboratório estável.
