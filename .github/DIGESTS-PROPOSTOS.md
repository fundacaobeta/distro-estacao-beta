# Digests dos `FROM` e `ARG BASE` (aplicados)

Aplicados em 17/12/2026 em todos os Dockerfile/Containerfile do produto e de `lab/`. Os digests são os do índice multi-arquitetura (amd64 e arm64), lidos com `docker buildx imagetools inspect <imagem> --format '{{.Manifest.Digest}}'`.

| Imagem | Digest |
|---|---|
| `debian:13` e `debian:trixie` (mesmo digest) | `sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2` |
| `debian:13-slim` e `debian:trixie-slim` (mesmo digest) | `sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0` |
| `debian:bookworm-slim` | `sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e` |
| `node:22-slim` | `sha256:bb1bfa8eeb0ecbb463fc52f1b689d147b73f53cc57ab6cf0d22eb27504e27070` |
| `fedora:42` | `sha256:99e203b80b1c3d8f7e161ec10a68fd02b081ef83a3963553e513c82846b97814` |
| `quay.io/fedora/fedora-bootc:43` | `sha256:836e4f50ba2840c7bd01639ebcddc3f85b9e1c32388d83442065a216b133aff7` |
| `quay.io/almalinuxorg/almalinux-bootc:10` | `sha256:883cec05fa46a443476388685f35becef7d2debb8e6de0498ac4619314809cc5` |

## Atualização
- Arquivos chamados `Dockerfile*` ou `Containerfile*` nos diretórios de `.github/dependabot.yml`: o Dependabot (`docker`) abre o PR semanal. O leitor dele casa `/dockerfile|containerfile/i` (`docker/lib/dependabot/docker/file_fetcher.rb` no dependabot-core). A documentação oficial não cita `Containerfile`, então confira no primeiro PR.
- `ARG BASE=imagem@sha256:...` seguido de `FROM ${BASE}` (`estacao/imagens/*/Containerfile*` e `estacao/pacotes/fontes/empacotamento/Containerfile.camada`): o Dependabot não resolve o `ARG`. Atualização manual, a cada mudança de tag ou no mínimo uma vez por mês: leia o digest novo com o comando acima e troque o valor padrão do `ARG` nos arquivos listados. Lembrete: issue recorrente no repositório.
- Um digest fixo deixa de receber correções de segurança da imagem base até a troca.
