# Edição Workstation: camada de imagem

Camada acrescentada à Comum para os perfis `engenharia-cad`, `geoprocessamento`, `audiovisual` e `desenvolvimento`. Spec dona: `estacao/edicao-workstation`. Decisões (Proposto): `estacao/edicao-workstation`, `estacao/workstation-excecoes-as-travas` e `estacao/workstation-driver-nvidia`. Estudo, medições e o que não foi provado: [ESTUDO.md](ESTUDO.md).

## Conteúdo
- `rootfs/usr/libexec/beta/verificar-workstation`: portão do build. Confere os aplicativos, o Mesa, a **ausência** de driver proprietário da NVIDIA e de Flatpak, o editor Kate, o podman sem setuid, `newuidmap` e `newgidmap`, e a marca de edição.
- `rootfs/etc/estacao-beta/edicao`: texto `workstation`.
- `modulos/vscodium/`: módulo **opcional** (não faz parte da Workstation), ligado pela TI por máquina ou por tenant. O `verificar-workstation` só confere o VSCodium quando o módulo está presente. Ver [modulos/vscodium/README.md](modulos/vscodium/README.md) e a ADR `estacao/vscodium-modulo-opcional`.
- `../<base>/Containerfile.workstation`: uma por base (`debian`, `fedora-bootc`, `alma-atomic`). Cada uma repete o `ARG BASE` com o digest da Comum e acrescenta a camada.
- `testar.sh`: teste curto, sem Docker e sem rede.

## Construir
```
EDICAO=workstation PREFIXO=beta-workstation ./construir.sh debian     # a partir de estacao/imagens/
```
A imagem fica em `$PREFIXO/debian-workstation:base`. Estimativa do apt para o Debian 13 arm64: cerca de 5,7 GB instalados e 1,3 GB de download. O VSCodium não entra (módulo opcional). Precisa de pelo menos 20 GB livres no disco do Docker. `BETA_COM_DOCKER=1 sh testar.sh` roda o verificador nas imagens existentes.

## `BETA_WS_AUSENTES_CONHECIDOS`
Lista de aplicativos que a base não tem no repositório. Cada um sai como `AVISO ausente-conhecido-na-base` e não reprova o build. Fica só nos `Containerfile` do Fedora (`freecad`) e do Alma (seis aplicativos).

## Excecões às travas
Não estão na imagem. Entram na instalação das políticas: `estacao/politicas/instalar.sh --edicao workstation --perfil <perfil>`.
