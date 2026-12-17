# lab/antivirus

Laboratório da issue #71 (antivírus open source). O estudo completo, com fontes, números e o que falta verificar, está em [ESTUDO.md](ESTUDO.md). Os rascunhos para `docs/` estão em [proposta-spec.md](proposta-spec.md) (`seguranca/defesa-contra-malware`) e [proposta-adr.md](proposta-adr.md) (`seguranca/antivirus-nos-pontos-de-passagem`).

## Conteúdo

| Arquivo | O que é |
|---|---|
| `Dockerfile` | Debian 13 com ClamAV 1.4.6, `clamdscan`, YARA, Samba, `smbclient`, nginx e cvdupdate |
| `rodar-lab.sh` | Constrói a imagem, baixa as assinaturas, roda as medições e provas abaixo e remove o contêiner e a imagem |
| `medir-clamav.sh` | RAM e carga do `clamd`; `clamscan` contra `clamdscan`; EICAR e ZIP gerados na hora |
| `medir-onaccess.sh` | `clamonacc` em ext4 loop, com `PREVENCAO=yes` ou `no` |
| `medir-reload.sh` | Pico de RAM na recarga do banco (`ConcurrentDatabaseReload yes` e `no`) |
| `espelho.sh` | cvdupdate, nginx, `freshclam` só pelo espelho e verificação da assinatura dos `.cvd` |
| `provar-pendrive.sh` | Pendrive simulado (imagem loop), varredura, quarentena e evento |
| `provar-smb.sh` | Samba `vfs_virusfilter` com `clamd`. A senha de laboratório é gerada na hora |
| `estacao/beta-av-evento` | Tratador de detecção: quarentena e evento no journald, ou JSONL sem journald |
| `estacao/beta-av-pendrive` | Varredura do ponto de montagem (clamd local, clamd remoto ou clamscan) |
| `estacao/99-beta-av-pendrive.rules`, `estacao/beta-av-pendrive@.service` | Regra udev e unidade systemd. **Escritas, não testadas** (o contêiner não tem udev nem systemd) |
| `resultados/` | Saídas da rodada de 16 e 17/12/2026 |
| `testar.sh` | Teste curto sem rede e sem Docker. `BETA_COM_DOCKER=1` chama o `rodar-lab.sh` |

## Uso

```
sh lab/antivirus/testar.sh                        # sintaxe, resultados e tratador de eventos (nome hostil)
BETA_COM_DOCKER=1 sh lab/antivirus/testar.sh      # refaz tudo em contêiner: rede, ~1,5 GB de disco, ~10 min
```

O contêiner roda com `--privileged` por causa do loop mount e do `fanotify`. Use só em máquina de laboratório. Os testes usam apenas o arquivo EICAR, gerado na hora. Nenhum malware real entra no repositório ou no contêiner.

Para entrar no `make test-lab`, o `lab/testar.sh` precisa chamar `sh ./antivirus/testar.sh`. Esse arquivo é de outra área e não foi editado.
