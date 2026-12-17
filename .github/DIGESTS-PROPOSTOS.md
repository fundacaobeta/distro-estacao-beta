# Digests propostos para os `FROM` sem digest

Não editei os Dockerfiles do produto. Os digests abaixo foram lidos do registro em 17/12/2026 (índice multi-arquitetura, serve a amd64 e arm64). Forma: `FROM debian:13-slim@sha256:...`. O Dependabot (`docker`) atualiza o digest junto com a tag nos arquivos chamados `Dockerfile*`; os `Containerfile` ficam sem atualização automática.

| Imagem | Digest |
|---|---|
| `debian:13` e `debian:trixie` (mesmo digest) | `sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2` |
| `debian:13-slim` e `debian:trixie-slim` (mesmo digest) | `sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0` |
| `debian:bookworm-slim` | `sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e` |
| `node:22-slim` | `sha256:bb1bfa8eeb0ecbb463fc52f1b689d147b73f53cc57ab6cf0d22eb27504e27070` |
| `fedora:42` | `sha256:99e203b80b1c3d8f7e161ec10a68fd02b081ef83a3963553e513c82846b97814` |
| `quay.io/fedora/fedora-bootc:43` | não obtido: o quay.io recusou a consulta anônima. Rodar `skopeo inspect --format '{{.Digest}}' docker://quay.io/fedora/fedora-bootc:43` |
| `quay.io/almalinuxorg/almalinux-bootc:10` | não obtido, mesmo motivo |

## Arquivos (somente os do produto)
| Arquivo | `FROM` atual | Digest a usar |
|---|---|---|
| `alicerce/identidade/laboratorio-ad/dc/Dockerfile`, `.../estacao/Dockerfile`, `alicerce/senhas/lab/chromium/Dockerfile`, `alicerce/control/poc/agentes/Dockerfile.debian` | `debian:13` | debian:13 |
| `alicerce/senhas/lab/Dockerfile.bw` | `node:22-slim` | node:22-slim |
| `alicerce/extensao-navegador/teste-integracao/Dockerfile` | `debian:trixie-slim` | debian:trixie-slim |
| `alicerce/control/poc/agentes/Dockerfile.fedora` | `fedora:42` | fedora:42 |
| `estacao/politicas/testes/Dockerfile.debian13`, `estacao/politicas/eventos/testes/Dockerfile.ferramentas`, `.../Dockerfile.wazuh`, `estacao/politicas/rede/testes/Dockerfile`, `estacao/politicas/certificados/testes/Dockerfile.debian13` | `debian:13` | debian:13 |
| `estacao/imagens/debian/Containerfile`, `Containerfile.comum` | `ARG BASE=debian:13-slim` | debian:13-slim (no valor padrão do `ARG`) |
| `estacao/pacotes/fontes/empacotamento/Containerfile.camada` | `ARG BASE=debian:trixie-slim` | debian:trixie-slim |
| `estacao/imagens/fedora-bootc/Containerfile`, `Containerfile.comum` | `ARG BASE=quay.io/fedora/fedora-bootc:43` | pendente (quay) |
| `estacao/imagens/alma-atomic/Containerfile`, `Containerfile.comum` | `ARG BASE=quay.io/almalinuxorg/almalinux-bootc:10` | pendente (quay) |

Fora da lista: `lab/*` (laboratório; `debian:trixie`, `trixie-slim`, `13`, `bookworm-slim` com os mesmos digests da tabela), `lab/office/Dockerfile.layout` (`FROM beta-lab:artcraft`, imagem local) e `alicerce/control/poc/segredos/fleet-src/` (código de terceiros, já com digests em quase todos).
Atenção: `debian:13` fixado por digest deixa de receber correções de segurança até o Dependabot abrir o PR de atualização. Ele só atua nos `Dockerfile*`; para os `Containerfile` a atualização é manual.
