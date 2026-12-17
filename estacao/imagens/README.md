# imagens: protótipo das bases da Estação Beta

Constrói e mede as três bases finalistas (Fedora bootc 43, AlmaLinux 10 bootc e Debian 13) com a edição Lite e a camada comum. Os resultados estão em [RESULTADOS.md](RESULTADOS.md). Spec dona: `estacao/base-e-build`.

## Estrutura
- `fedora-bootc/`, `alma-atomic/`, `debian/`: um `Containerfile` por base. O contexto de build é este diretório.
- `comum/rootfs/`: camada comum copiada para dentro das três imagens (noexec em `/home` e `/tmp`, regra polkit sem instalação, aviso do Flatpak e `verificar-camada-comum`).
- `workstation/rootfs/`: camada Workstation (verificador próprio). Cada base tem também um `Containerfile.workstation`. Ver [workstation/README.md](workstation/README.md).
- `construir.sh`, `medir.sh`: construção e medição (`EDICAO=lite|comum|workstation`).
- `resultados/`: JSONL de cada rodada. `saida/`: logs e tempos (não versionado).
- `testar.sh`: teste curto para `make test-estacao`.

## Construir
```
./construir.sh                      # as três bases
./construir.sh debian               # uma base
PLATAFORMA=linux/amd64/v2 ./construir.sh alma-atomic
```
Variáveis: `PLATAFORMA` (padrão `linux/arm64`), `ROTULO`, `PREFIXO` (`beta-proto`), `PACOTE_EXTRA`, `SAIDA`, `MOTOR` (`docker` ou `podman`), `SEM_CACHE=1`. Cada build grava `saida/<base>.<rotulo>.log` e `.tempo`. O último `RUN` de cada Containerfile executa `verificar-camada-comum` e reprova o build se algo faltar.

## Medir
```
RODADA=rodada-2 PACOTE_EXTRA=htop ./medir.sh [base ...]
```
Precisa de `jq` e da imagem `:base` pronta. O `medir.sh` mede tamanho, camadas, pacotes e bootc, refaz o build com um pacote a mais (`:incr`) e acrescenta uma linha ao JSONL. `PULAR_INCREMENTAL=1` omite o incremental. Ele não apaga imagens.

### Esquema do JSONL (`resultados/<rodada>.jsonl`)
Uma linha JSON por base e por medição:

| Campo | Tipo | Significado |
|---|---|---|
| `rodada` | texto | identificador da rodada |
| `data_utc` | texto | momento do registro (ISO 8601) |
| `base` | texto | `fedora-bootc`, `alma-atomic` ou `debian` |
| `plataforma` | texto | por exemplo `linux/arm64` |
| `build` | texto | `ok` ou `falha` (se `falha`, vêm `tempo_build_s` e `erro`, sem os demais) |
| `bootc` | booleano | a imagem tem o binário `bootc` |
| `tempo_build_s` | inteiro | segundos do build frio |
| `tamanho_bytes` | inteiro | tamanho da imagem no Docker |
| `camadas` | inteiro | número de camadas (diffids) |
| `pacotes` | inteiro | pacotes instalados (`rpm -qa` ou `dpkg-query`) |
| `incremental.pacote_extra` | texto | pacote da atualização simulada |
| `incremental.build` | texto | `ok`, `falha` ou `null` |
| `incremental.tempo_s` | inteiro ou null | segundos do build incremental |
| `incremental.camadas_novas` | inteiro ou null | camadas que a base não tinha |
| `incremental.bytes_camadas_novas` | inteiro ou null | soma do tamanho dessas camadas |
| `incremental.tamanho_bytes` | inteiro ou null | tamanho da imagem `:incr` |

## Verificar a camada comum
`testar.sh` (sem Docker, sem rede) roda `sh -n`/`bash -n` nos scripts, confere que os Containerfiles não estão vazios e que o JSONL é válido:
```
sh estacao/imagens/testar.sh              # ou: make test-estacao
BETA_COM_DOCKER=1 sh testar.sh    # também roda a verificação nas imagens já construídas
```
Com Docker, usa `docker run --rm` com `PREFIXO`, `ROTULO` e `BASES` configuráveis. O resultado é estático: presença de arquivos e binários, não comportamento em máquina inicializada.

## Como a CI usaria
Scripts em POSIX sh ou bash, sem dependência de uma forja (GitHub Actions ou Forgejo), chamados por `ci/testar.sh estacao`. O job rápido roda só `testar.sh`. Um job separado, em runner com Docker, roda `./construir.sh` e `BETA_COM_DOCKER=1 sh testar.sh` quando mudar `estacao/imagens/`. A publicação da imagem e o build com amd64/v2 ficam em job manual.

## Assinatura (só descrita, não implementada)
A imagem publicada em registro seria assinada com `cosign` (chave do projeto fora do repositório, ou assinatura sem chave pelo emissor OIDC da forja). A estação verificaria a assinatura antes do `bootc switch` ou `bootc upgrade`. Nada disso foi exercitado nesta rodada. A chave e o registro exigem decisão da pessoa responsável `[humano]`.

## Limites
Veja a seção "Limites" em [RESULTADOS.md](RESULTADOS.md): arm64 em contêiner, sem boot nem Secure Boot, Debian sem bootc e Alma com Weston no lugar do Xfce.
