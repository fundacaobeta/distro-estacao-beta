# lab/wine: matriz de compatibilidade Wine

Harness que instala aplicativos Windows públicos da administração num Wine estável (WineHQ) dentro de um contêiner com Xvfb, tenta abri-los e grava uma linha JSON por aplicativo (insumo da `compat-db`, spec `aplicativos/compatibilidade-windows`). Resultado da rodada 1 e limites: [RESULTADOS.md](RESULTADOS.md).

## Arquivos
- `apps.tsv`: lista de aplicativos (id, nome, versão, fornecedor, arquivo, URL oficial, tipo, argumentos silenciosos, alternativa nativa, alternativa web).
- `rodar.sh`: lado do host. Baixa (opcional), constrói a imagem e roda o contêiner sem rede.
- `container/rodar-dentro.sh`: lado do contêiner. Um prefixo Wine novo por aplicativo.
- `imagem/Dockerfile`: Debian 13 + `winehq-stable` + Xvfb + xdotool + JRE.
- `verificar.sh`: verificação curta (sintaxe, `apps.tsv`, esquema do JSONL, hashes). Sem Docker nem rede. Serve para `make test`.
- `cache/` (ignorado pelo git): instaladores baixados. Nunca versionar binários.

## Reproduzir
```sh
cd lab/wine
./rodar.sh --baixar --rodada 2            # baixa dos sites oficiais, roda tudo
./rodar.sh --apps receitanet,sped-ecd     # só alguns
./rodar.sh --plataforma linux/amd64 --espera 120
./verificar.sh                            # confere esquema e hashes
```
Em x86-64 real não há emulação. No Mac arm64, o Wine só roda com a Rosetta ativada no Docker Desktop (com QEMU ele aborta, ver RESULTADOS.md). Variáveis: `CACHE`, `SAIDA_DIR`, `IMAGEM`, `REDE` (padrão `none`), `MEM` (padrão `6g`). Requisitos: Docker, `curl`, `jq` no host para verificar.

## Esquema de `resultados/rodada-N.jsonl`
Uma linha por aplicativo e rodada:

| Campo | Significado |
|---|---|
| `rodada`, `data` | número da rodada e data UTC |
| `app`, `nome`, `versao`, `fornecedor` | identificação |
| `fonte_url`, `arquivo` | URL oficial e nome do instalador |
| `baixado`, `sha256` | se o arquivo estava no cache e o SHA-256 calculado |
| `sha256_publicado` | hash divulgado pela fonte (`null` se não publica) |
| `wine_versao`, `plataforma` | `wine --version` e plataforma do contêiner |
| `resultado` | `funciona`, `instala_nao_abre`, `nao_instala`, `inconclusivo_ambiente` (Wine não sobe) ou `nao_baixado` |
| `instalou`, `abriu_janela`, `janelas_visiveis`, `executavel_aberto` | instalou = surgiu `.exe` novo no prefixo; abriu = janela visível no Xvfb |
| `erro` | primeira mensagem relevante do log (ou `null`) |
| `tempo_instalacao_s`, `tempo_abertura_s` | tempos em segundos |
| `nativo` | `{existe, url, nota}`: alternativa Linux oficial (degrau 0) |
| `web` | `{existe, nota}`: alternativa web oficial (degrau 1) |
| `degrau_sugerido` | `nativo`, `web`, `wine`, `convivencia` ou `indeterminado` |
| `degraus_alternativos`, `motivo` | outros degraus que funcionam e a razão da escolha |
| `exige_licenca_windows` | sempre `false` (R4 da spec) |

Regra do degrau: nativo se existe; senão web; senão wine se `funciona`; senão convivência se o Wine falhou de verdade; `indeterminado` se não foi medido. O ReactOS (degrau 3) é do laboratório à parte.

## Cuidados
- Só fontes oficiais, sem login nem contrato de aceite. O harness não captura tela, só conta janelas e lê títulos.
- `--baixar` espera 5 s entre downloads (a Caixa respondeu 429 sob pressão).
- Instalação "silenciosa" depende de cada instalador (`args_silenciosos` em `apps.tsv`, ainda não validados em Wine real). Se um instalador pedir interação, o tempo limite (900 s) registra `nao_instala`, o que pode ser falso negativo: rodar com `--apps ID` e inspecionar o contêiner manualmente. Os logs completos ficam em `/tmp/lab-work` dentro do contêiner e não são exportados (só a primeira linha de erro vai ao JSONL).
