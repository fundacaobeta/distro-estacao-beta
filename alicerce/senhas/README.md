# alicerce/senhas

Estudo e provas do Bitwarden nas estações, com servidor Vaultwarden (issue #70). Leia `ESTUDO.md` primeiro: ele separa o que foi provado do que só foi lido. O estado da última retomada está em `ESTUDO.md` §0.

Decisões do dono de 17/12: o servidor é o Vaultwarden. A extensão vai nas edições Comum, Lite e Escolar. O app desktop vai só na Comum.

- `ESTUDO.md`: comparação de servidores, SSO, formatos do app, RAM, Windows e macOS, backup, LGPD e o sincronizador (§9).
- `proposta-spec.md`, `proposta-adr.md`: rascunhos para `docs/`, já ajustados às decisões do dono. Não estão em `docs/`.
- `politica/gerar.py`: gera a política gerenciada do Chromium (forcelist e managed storage). Com `--edicao comum|lite|escolar --componentes`, informa o que cada edição instala.
- `lab/`: provas com Docker (`BETA_COM_DOCKER=1`): `provar-servidor.sh`, `provar-sso.sh` (roda depois do anterior), `medir-ram-desktop.sh` e `chromium/`.
- `sincronizador/`: protótipo que liga os grupos `sec-*` do Keycloak às coleções (`sincronizar.mjs`) e a prova dele (`provar.sh`).
- `fontes/`: hashes das licenças lidas, o esquema `managed_schema` da extensão e as saídas das provas (`prova-*.log`, `medicao-ram-desktop.log`). `prova-servidor-parcial.log` é a rodada interrompida de 16/12.
- `testar.sh`: testes curtos, sem rede e sem Docker.

Chromium headless (depois de `provar-servidor.sh`, com `beta-senhas-vw` em pé ou não, porque o teste só lê a política):

```sh
docker build -t beta-senhas-chromium:1 alicerce/senhas/lab/chromium
docker run --rm --name beta-senhas-chromium -e BETA_SERVIDOR=https://beta-senhas-vw \
  -v "$PWD/alicerce/senhas:/senhas:ro" beta-senhas-chromium:1 python3 /senhas/lab/chromium/teste.py
```

## Recursos Docker em 17/12 (prefixo `beta-senhas-`)

Todos ficam parados e nenhum foi apagado. Para remover, é preciso aprovar a lista.

| Recurso | Tamanho | Serve para | Proposta |
|---|---|---|---|
| contêiner `beta-senhas-vw` (parado) | 8 kB | Vaultwarden do laboratório | remover. Os scripts o recriam |
| contêiner `beta-senhas-kc` (parado) | 164 MB de camada | Keycloak do laboratório | remover. Os scripts o recriam |
| volume `beta-senhas-dados` | 0,8 MB | dados do Vaultwarden de teste | remover |
| volumes `beta-senhas-estado-alice`, `beta-senhas-estado-bob` | 27 kB cada | estado do `bw` | remover |
| rede `beta-senhas-rede` | — | rede do laboratório | remover |
| imagem `beta-senhas-chromium:1` | 1,37 GB | teste do Chromium | remover se não houver nova rodada |
| imagem `beta-senhas-bw:1` | 473 MB | `bw` e Node das provas | manter enquanto houver provas |

Imagens de terceiros usadas, que podem ser de outras frentes: `vaultwarden/server:1.37.5`, `quay.io/keycloak/keycloak:26.4` e `debian:13`. Não as removo.
