# Atualizações propostas de versões fixadas

Lista de verificação de 21/12/2026. Nada aqui foi aplicado: `estacao/**` não foi alterada. Cada linha traz o comando para conferir antes de qualquer troca. Os digests só valem depois de rodar o comando no momento da troca.

| Item fixado | Onde | Valor atual | Proposta | Comando de verificação |
|---|---|---|---|---|
| `fedora-bootc` | `estacao/imagens/fedora-bootc/Containerfile*` (`ARG BASE`) | **Aplicado em 22/12/2026:** `:45@sha256:84d3b4c6...` (antes `:43`, fim de vida em 02/12/2026) | nada a fazer; renovar antes de 08/12/2027 (ver ADR `estacao/fedora-bootc-release-suportada`) | `docker buildx imagetools inspect quay.io/fedora/fedora-bootc:45` |
| `fedora:42` | `.github/DIGESTS-PROPOSTOS.md` e Containerfiles que o usam | Fedora 42, fim de vida em 27/05/2026 | `fedora:44` ou `fedora:45`, conforme o uso (contêiner de ferramenta) | `docker buildx imagetools inspect fedora:45` e `grep -rn "fedora:42" estacao lab .github` |
| `almalinux-bootc:10` | `estacao/imagens/alma-atomic/Containerfile*` | digest de `:10` fixado em 17/12/2026 | manter a série 10; renovar o digest | `docker buildx imagetools inspect quay.io/almalinuxorg/almalinux-bootc:10` e comparar com `10.3` |
| `debian:13-slim` | `estacao/imagens/debian/Containerfile*` | digest fixado em 17/12/2026; Debian 13.8 saiu em 21/11/2026 | renovar o digest | `docker buildx imagetools inspect debian:13-slim` |
| bootc usado nos testes | `estacao/instalador/ESTUDO.md` ("1.17.1") | 1.17.1 | 1.17.7; repetir o teste de `to-disk` e conferir leitura do journal | `bootc --version` dentro da imagem nova; `gh api repos/bootc-dev/bootc/releases/latest --jq .tag_name` |
| Chromium nas imagens | pacote da base | Debian trixie-security 156.0.8078.159; upstream 159.0.8154.112 | acompanhar; definir prazo de atualização depois de aviso crítico | `curl -s https://security-tracker.debian.org/tracker/source-package/chromium` e `curl -s 'https://chromiumdash.appspot.com/fetch_releases?channel=Stable&platform=Linux&num=1'` |
| Plasma nas imagens | pacote da base | não confirmado; série LTS 6.6 vai até 17/02/2029 | avaliar fixar a LTS | `rpm -q plasma-workspace` ou `dpkg -l plasma-workspace` dentro da imagem construída |
| `bootc-image-builder` | usado só em texto de estudo | imagem `quay.io/centos-bootc/bootc-image-builder` ainda publicada; fontes em `osbuild/image-builder` | ao adotar, fixar por digest | `docker buildx imagetools inspect quay.io/centos-bootc/bootc-image-builder:latest` |

## Observação
O Dependabot não resolve `ARG BASE=imagem@sha256:...` (`.github/DIGESTS-PROPOSTOS.md`). Uma verificação periódica, por exemplo mensal, que rode os comandos da tabela e compare com `endoflife.date`, cobre o buraco. Fica como sugestão, não como mudança feita.
