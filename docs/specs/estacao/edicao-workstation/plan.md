# Plano — estacao/edicao-workstation

## 1. Arquitetura

```
imagem da base (estacao/base-e-build)
  └─ camada comum (estacao/imagens/comum/rootfs: noexec, polkit, Flatpak ausente)
       └─ Plasma + Chromium + fontes + fapolicyd + USBGuard      = Containerfile.comum
            └─ camada Workstation (aplicativos, Mesa, podman, Kate, auditd)  = Containerfile.workstation
            └─ módulo opcional vscodium (camada própria, só se a TI ligar) = workstation/modulos/vscodium/Containerfile.vscodium
perfil (engenharia-cad | geoprocessamento | audiovisual | desenvolvimento) = política aplicada na instalação
```

- A imagem não carrega exceção a trava. As exceções são arquivos de `estacao/politicas/desktop/workstation/`, instalados por `instalar.sh --edicao workstation --perfil <perfil>`. Sem `--perfil`, a instalação é recusada.
- Só o perfil `desenvolvimento` recebe: sysctl de namespaces de usuário aberto, regras de auditoria `beta-userns`, `/srv/dev` (montagem, `tmpfiles.d`, `profile.d`) e a regra `allow_log` do fapolicyd.
- Todos os perfis da Workstation recebem o teto de prazo de escrita em USB (`/etc/beta/usb-escrita-prazo-max`) e o marcador de perfil (`/etc/estacao-beta/perfil`).
- O navegador usa `chromium/edicoes/workstation/10-edicao.json`, cópia da Comum. O teste compara as políticas efetivas das duas edições.

## 2. Componentes e licenças (conferidas em 17/12/2026)

| Componente | Papel | Licença | Fonte da conferência |
|---|---|---|---|
| FreeCAD | CAD paramétrico | LGPL-2.1 | `LICENSE` do repositório FreeCAD/FreeCAD |
| LibreCAD | CAD 2D | GPL-2.0 | `LICENSE` do repositório LibreCAD/LibreCAD ("LibreCAD and the GPLv2") |
| QGIS | Geoprocessamento | GPL-2.0 | `COPYING` do repositório qgis/QGIS |
| Blender | 3D e vídeo | GPL (só GPL, sem outra licença) | `COPYING` do repositório blender/blender |
| Kdenlive | Edição de vídeo | GPL-3.0 | `COPYING` do repositório KDE/kdenlive |
| Inkscape | Vetores | GPL (versão não conferida) | `debian/copyright` do pacote `inkscape` 1.4-6, "GPL and public-domain" |
| GIMP | Imagem | GPL (o núcleo; bibliotecas em LGPL) | `LICENSE` do repositório GNOME/gimp |
| Kate | Editor | mistura de LGPL-2.0+ e GPL-2.0 | `debian/copyright` do pacote `kate` 25.04.3 |
| git | Controle de versão | GPL-2.0 | `COPYING` do repositório git/git |
| podman | Contêineres rootless | Apache-2.0 | `LICENSE` do repositório containers/podman |
| bubblewrap | Sandbox | LGPL-2.1 | `LICENSE` do repositório containers/bubblewrap |
| VSCodium 1.143.17232 | Editor de código | MIT | `LICENSE` do repositório VSCodium/vscodium. Módulo opcional (R13), fora da camada Workstation. Binário do release oficial, sha256 fixado. O marketplace e a telemetria da Microsoft não fazem parte dele |
| Mesa (nouveau, NVK, radeonsi, Intel) | GPU livre | MIT | docs.mesa3d.org/license |
| Driver NVIDIA proprietário | Fora da imagem | Proprietária, gratuita, fora de `main` no Debian | Debian (sources.debian.org, área non-free). Texto da licença NVIDIA não lido nesta rodada: **não verificado** |

Os pacotes Debian vêm de `main`, o que o apt mostrou ao resolver todos sem habilitar `non-free`. A versão exata de licença do Inkscape, do Kate e do GIMP no pacote não foi lida arquivo a arquivo: **não verificado**. Os componentes de terceiros dentro de cada aplicativo (bibliotecas, plugins) não foram auditados. Falta a conferência por SBOM (`seguranca/cadeia-de-software-segura`).

## 3. Contratos

- **Perfil de uso:** definido por `estacao/instalador-e-provisionamento`. Esta spec só acrescenta o valor `workstation` a `edicao_preferida` e a `edicoes.permitidas` (`config/esquema/tenant.v1.schema.yaml`). Nenhum contrato novo é criado.
- **Marcadores na máquina:** `/etc/estacao-beta/edicao` (na imagem, texto `workstation`), `/etc/estacao-beta/perfil` e `/etc/beta/usb-escrita-prazo-max` (na instalação das políticas).
- **Auxiliar de USB:** `usb-escrita-permitida` lê o teto. Sem o arquivo ou com conteúdo inválido, o comportamento da D23 não muda.

## 4. Decisões de desenho

- **Imagem própria, não rótulo.** Os pacotes pesam cerca de 3,5 GB instalados a mais que a Comum, e instalá-los em Comum e Lite afetaria máquinas de 4 GB.
- **Exceção por perfil, não por edição.** Três dos quatro perfis não precisam de nenhuma exceção a trava de execução. O desenvolvimento é o único que compila.
- **`/srv/dev` em vez de afrouxar `/home`.** `/home` continua `noexec`. Caches de cargo, go e npm vão para `/srv/dev/<usuário>` por `profile.d`.
- **Teto de prazo no auxiliar existente.** Mudar o auxiliar com uma checagem opcional evita um segundo caminho para a escrita em USB.
- **VSCodium com sha256 fixado.** Repositório apt ou rpm de terceiros trocaria o pacote sem aviso. O .deb e o .rpm do release têm sha256 por arquitetura no `instalar-vscodium.sh` do módulo. Em imagem bootc o módulo entra pelo Containerfile do tenant (camada `Containerfile.vscodium` sobre a Workstation), nunca por instalação em runtime.
- **Mesa só.** `estacao/workstation-driver-nvidia`.

## 5. Riscos

- Sem namespaces fechados no perfil `desenvolvimento`, o contorno de `noexec` por `unshare -rm` com `tmpfs` volta a existir. A auditoria registra, não impede.
- O conjunto de pacotes é grande (cerca de 1.470 pacotes na camada Workstation e Comum juntas no Debian, segundo o apt). A superfície de CVE cresce com ele.
- Electron (VSCodium) com `chrome-sandbox` setuid: o helper é um binário setuid a mais. O verificador exige o bit, e a presença do helper foi conferida só na imagem Debian, que ainda não foi construída.
- Em AlmaLinux 10 e Fedora 43, alguns aplicativos não estão no repositório (ver ADR `estacao/edicao-workstation`).
