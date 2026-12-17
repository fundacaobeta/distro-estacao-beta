# Estudo da edição Workstation

Data: 17/12/2026. Máquina: macOS arm64, Docker Desktop (7,7 GiB de RAM na VM). Tudo em linux/arm64.

## O que foi provado (comando e resultado)
| Item | Como | Resultado |
|---|---|---|
| Pacotes existem no Debian 13 `main` | `apt-cache policy` no `debian:13` | Todos os pacotes da lista têm candidato, menos `codium` (não é do Debian) e `nvidia-driver` (é `non-free`, fora da lista de fontes padrão) |
| Resolução de dependências, Comum e Comum+Workstation | `apt-get install -s` e `--print-uris` no digest fixado do `debian:13-slim` | Comum: 908 pacotes, 570 MB de download, 2.128 MB instalados. Comum+Workstation: 1.475 pacotes, 1.349 MB, 5.662 MB. Estimativa por `Installed-Size`, sem a base e sem o VSCodium |
| Imagem de ferramentas e VSCodium | build de `beta-workstation/mini:base` (Containerfile temporário com o mesmo bloco do VSCodium, podman, bubblewrap, git, auditd, Mesa) | Build ok. Imagem de 2,26 GB. `verificar-workstation` passou, com os sete aplicativos pesados como AVISO. `chrome-sandbox` do VSCodium veio `-rwsr-xr-x`. podman 5.4.2, bubblewrap 0.12.0, git 2.47.3 |
| O verificador reprova o que deve | `docker run --rm` na imagem mini | Com `libnvidia-glcore.so` criado: `FALHA nvidia-proprietario-ausente`. Com `chmod 755` no `chrome-sandbox`: `FALHA codium-chrome-sandbox-setuid`. Sem a lista de ausentes: código 1 |
| Achado do verificador | Primeira execução na imagem mini | `FALHA mesa-dri`: o `ls` com dois padrões falhava quando um não casava. Corrigido com a função `existe` e repetido |
| Sha256 do VSCodium | `gh api repos/VSCodium/vscodium/releases/latest` (campo `digest`) | `.deb` arm64 `7b0c60ea…`, amd64 `988330df…`; `.rpm` aarch64 `d8577b91…`, x86_64 `2e7a6ca0…`. O build confere o do arm64 com `sha256sum -c` |
| Disponibilidade em Fedora 43 | `dnf repoquery` na imagem `fedora-bootc:43` (digest fixado), aarch64 | Achados: LibreCAD, Inkscape, GIMP, QGIS, Blender, Kdenlive, git, podman, bubblewrap, passt. **FreeCAD não apareceu** |
| Disponibilidade em AlmaLinux 10 | mesma consulta, com `epel-release` e `crb enable` | Achado: Kdenlive 26.04.3 (e as ferramentas). **Não apareceram** FreeCAD, LibreCAD, Inkscape, GIMP, QGIS e Blender |
| Políticas por perfil | `estacao/politicas/testes/test_workstation.py` | 113 verificações OK (userns por perfil e base, auditoria, fapolicyd, montagem, teto de USB, USBGuard, navegador igual ao da Comum) |
| `make -k test` | repositório inteiro, 17/12/2026 | `docs`, `config`, `ferramentas`, `lab`, `ci`: ok. `estacao`: 1 falha, o teste D23 "valor malformado", causado pelo diretório `/tmp/x` que já existia (não é desta frente). `alicerce`: 1 falha em `alicerce/servidor/imagem` (outra frente). `make avaliar PULAR=mutacao`: código 0 |
| Mutação | `ferramentas/avaliacao/mutacao/mutar.py --bateria workstation-estatico` | 18 de 18 mortas |

## O que foi só escrito
- `Containerfile.workstation` do Fedora e do Alma: não foram construídos. O Debian completo (Plasma, FreeCAD, QGIS, Blender e o resto) também não: o disco livre caiu de 30 GB para 8 GB durante a rodada, com builds de outras frentes, e a regra pede parar abaixo de 15 GB. A primeira tentativa foi interrompida na instalação da camada Comum.
- Tamanho final da imagem completa e RAM em repouso: **não medidos**. A estimativa do apt é a única referência.
- Fedora e Alma: a lista de pacotes foi escrita a partir da consulta ao repositório, sem `dnf install` (nem simulado).
- A regra `allow_log` do fapolicyd e o `tmpfs` dentro de um namespace de usuário não foram executados contra um fapolicyd real. A simulação é o avaliador do teste estático (mesma lógica de primeira regra que casa, `trust=1` tratado como "talvez").
- Auditoria `beta-userns`: sintaxe das regras do auditd não carregada (`auditctl -R`) nesta rodada.
- Licenças: ver tabela no plano da spec. Não verificado: versão exata da GPL no Inkscape, no Kate e no GIMP; texto da licença NVIDIA; SBOM.

## Exige pessoa `[humano]`
Decisões do dono (spec, seção 7), medição de nouveau/NVK contra o proprietário, RAM em máquina real de 16 GB, teste de `podman`/`bwrap` com o namespace aberto e cadastro de chave MOK se algum dia houver driver proprietário.

## Fontes
- Repositórios e arquivos de licença: `gh api repos/<org>/<repo>/license` e `contents/<arquivo>` em 17/12/2026.
- Debian: sources.debian.org (`debian/copyright` do inkscape 1.4-6 e do kate 25.04.3; área do `nvidia-graphics-drivers`). Mesa: docs.mesa3d.org/license.
- NVIDIA `open-gpu-kernel-modules`: `COPYING` (MIT, com GPL-2.0 quando ligado ao kernel).
