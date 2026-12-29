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

## Rodada de 18/12/2026: build e medição da Workstation Debian

Máquina: macOS arm64, Docker Desktop (7,7 GiB de RAM na VM), `linux/arm64`. Comandos: `EDICAO=comum ./construir.sh debian` e `EDICAO=workstation ./construir.sh debian`. Logs em `estacao/imagens/saida/` (ignorado pelo git, conferido com `git check-ignore`). Linhas em `estacao/imagens/resultados/workstation-1.jsonl`.

### Números
| Item | Valor |
|---|---|
| Comum (`beta-proto/debian-comum:base`) | 2.958.886.309 B (2,96 GB, medida do Docker), 5 camadas, 986 pacotes, build frio 815 s |
| Workstation (`beta-proto/debian-workstation:base`) | 8.709.887.926 B (8,71 GB, medida do Docker), 9 camadas, 1.548 pacotes |
| Camada Workstation sobre a Comum | 4.397.928.448 B (4,40 GB), soma das camadas novas no `docker history`: apt 3.755.208.704 B, VSCodium 642.629.632 B, o resto 90 KB |
| Tempo da camada Workstation | 365 s, com a Comum em cache (as camadas da Comum são idênticas às do build anterior). Soma Comum + Workstation: 1.180 s |
| Espaço usado por `/` dentro da imagem | `du -sx /` = 6,32 GB |
| RAM parada de um contêiner com a Workstation | `memory.current` do cgroup 5,8 MB (anon 3,5 MB), `docker stats` 648 KiB, 20 s após subir `sleep 3600` |

A medida do Docker (8,71 GB) é maior que a soma das camadas (4,40 GB) mais a Comum (2,96 GB) e maior que o `du` (6,32 GB). Não investiguei a diferença; ela vem do jeito como o Docker Desktop com containerd calcula o tamanho. Para comparar com as outras rodadas vale a medida do Docker. A estimativa do apt da rodada anterior (5.662 MB instalados, sem VSCodium) ficou perto do `du` somado ao VSCodium.

### Verificação (`verificar-camada-comum` e `verificar-workstation`, código 0 nos dois, sem pipe)
- Camada comum: 16 itens `ok`, entre eles `chrome-sandbox-setuid` do Chromium (`-rwsr-xr-x`), `flatpak-ausente`, `fapolicyd-permissivo` e `desktop-plasma-comum`.
- Camada Workstation: 23 itens `ok`. Aplicativos dos quatro perfis presentes: FreeCAD, LibreCAD, Inkscape, GIMP, QGIS, Blender, Kdenlive (engenharia-cad, geoprocessamento, audiovisual) e git, podman, bubblewrap, auditd, VSCodium (desenvolvimento). Também `codium-chrome-sandbox-setuid` (`/usr/share/codium/chrome-sandbox`, `-rwsr-xr-x`), `nvidia-proprietario-ausente`, `mesa-dri`, `mesa-vulkan`, `podman-sem-setuid`, `newuidmap`, `newgidmap`.
- Sem Firefox e sem LibreOffice: `dpkg -l` não lista nenhum pacote `firefox*` nem `libreoffice*` instalado, e o verificador agora confere (`sem-firefox-libreoffice`).

### Defeito achado e corrigido
O pedido era "VSCodium sem marketplace". A imagem construída vinha com `extensionsGallery` apontando para o Open VSX no `product.json` do VSCodium. O novo item do verificador reprovou a imagem antiga (`FALHA codium-sem-marketplace`, rodado nela com o script montado por `-v`). Correção mínima: um `RUN` em cada `Containerfile.workstation` (Debian, Fedora, Alma) que remove `extensionsGallery` com `python3`, e dois itens novos no `verificar-workstation` (`codium-sem-marketplace` e `sem-firefox-libreoffice`). Refeito o build do Debian (3 s, camadas anteriores em cache) e os dois verificadores passaram. Isso cobre só a retirada do marketplace. O catálogo de extensões da TI continua sendo a T9.

### DevTools bloqueado
Não está na imagem. A política `DeveloperToolsAvailability: 2` vive em `estacao/politicas/chromium/camada-comum/30-extensoes-e-apps.json` e é aplicada pelo instalador (a imagem não tem `/etc/chromium/policies`). Prova: `estacao/politicas/testes/test_workstation.py` (I5: "extensões bloqueadas por padrão e DevTools bloqueado", 0 falhas). Isso é prova da política renderizada, não do Chromium rodando com ela.

### Fedora bootc Workstation: não concluído
O build foi iniciado com 52 GB livres e interrompido por mim depois de cerca de 1.000 s, na instalação dos pacotes pelo `dnf` (278 de 405 baixados, com 8 erros de rede `Curl error 55/56` em um espelho), porque o disco livre caiu para 19 GB, abaixo do limite de 20 GB. A queda de 33 GB no intervalo não é toda deste build; outras frentes usam o mesmo disco. Nenhuma imagem Fedora foi gerada, nenhum `verificar` rodou nela, e nada foi medido. Segue valendo só o achado da rodada anterior: FreeCAD não aparece no repositório do Fedora 43 aarch64 (`dnf repoquery`). O `Containerfile.workstation` do Fedora o trata com `BETA_WS_AUSENTES_CONHECIDOS="freecad"`, sem contorno. O build Fedora precisa ser repetido com disco livre `[humano]`.

### O que não foi medido nesta rodada
- RAM com o desktop (Plasma, SDDM, systemd) rodando: a imagem foi iniciada como contêiner comum, sem init. O valor de 5,8 MB mede só o contêiner parado e não serve como estimativa de uso da estação (CA9 segue pendente, T14).
- Boot, login, GPU (Mesa em hardware real) e `podman`/`bwrap` rootless em execução (T11).
- amd64 e x86-64-v2; Alma; Fedora (acima).
- O build frio completo da Workstation em um só passo: a Comum e a Workstation foram construídas em sequência, e o tempo de 365 s é da camada Workstation com a Comum em cache.
- A causa da diferença entre a medida do Docker e a soma das camadas.

## Exige pessoa `[humano]`
Decisões do dono (spec, seção 7), medição de nouveau/NVK contra o proprietário, RAM em máquina real de 16 GB, teste de `podman`/`bwrap` com o namespace aberto e cadastro de chave MOK se algum dia houver driver proprietário.

## Fontes
- Repositórios e arquivos de licença: `gh api repos/<org>/<repo>/license` e `contents/<arquivo>` em 17/12/2026.
- Debian: sources.debian.org (`debian/copyright` do inkscape 1.4-6 e do kate 25.04.3; área do `nvidia-graphics-drivers`). Mesa: docs.mesa3d.org/license.
- NVIDIA `open-gpu-kernel-modules`: `COPYING` (MIT, com GPL-2.0 quando ligado ao kernel).

## Rodada de 22/12/2026: troca para Fedora bootc 45 (build não concluído)

- Base nova: `quay.io/fedora/fedora-bootc:45@sha256:84d3b4c6a7420f123f4c233fd468dc66fc9a9f0def243b7ea37c711b8e48dc82` (a `46` existe no quay.io mas não é release estável). ADR `estacao/fedora-bootc-release-suportada`.
- `EDICAO=comum ./construir.sh fedora-bootc` (arm64) foi iniciado com 25 GB livres no disco do Mac e interrompido por mim depois de cerca de 3 minutos na instalação de pacotes, quando o livre caiu para 19 GB, abaixo do piso de 20 GB. Não há tamanho, tempo, `verificar-camada-comum` nem `verificar-workstation` na 45. Também não foi tentada a Workstation. Nenhum cache ou imagem foi apagado.
- Pendente `[humano]` ou nova rodada com disco livre: liberar espaço (a lista a apagar precisa de aprovação) e rodar `EDICAO=comum` e `EDICAO=workstation` do `fedora-bootc`. O FreeCAD continua ausência conhecida no Fedora.
- Os testes estáticos passaram (ver relatório do commit): `estacao/imagens/testar.sh`, `workstation/testar.sh`, `make test-estacao`, `validar.py`, `make avaliar PULAR=mutacao` e o gate de cadeia (0 achados novos).
