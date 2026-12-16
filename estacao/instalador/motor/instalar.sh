#!/bin/sh
# Motor de instalacao da Estacao Beta (esqueleto, caminho bootc). Le o manifesto beta.instalacao/v1
# produzido pela decisao e executa; NAO decide nada.
#
# Modos (nenhum toca em disco real, exceto --executar):
#   --dry-run (padrao)  valida o manifesto, aplica politica e pacote do tenant numa raiz de
#                       preparo (temporaria ou --destino), grava o perfil no inventario e IMPRIME
#                       o comando bootc. Nao roda bootc: o bootc nao tem --dry-run (ver ESTUDO.md).
#   --loopback ARQ.img  roda de verdade `bootc install to-disk --via-loopback` DENTRO de um
#                       conteiner privilegiado, num arquivo de imagem. Precisa de Docker/Podman.
#   --executar          instala no disco informado. [humano] exige --disco /dev/X e
#                       --confirmo-apagar /dev/X (o mesmo valor). Nao testado neste prototipo.
#
# Uso:
#   instalar.sh --manifesto ARQ [--tenant DIR] [--maquina-id ID] [--destino DIR]
#               [--aceitar-sem-assinatura] [--imagem REF]
#               [--dry-run | --loopback ARQ.img [--tamanho 10G] [--origem-arquivo ARQ.tar] [--executor docker|podman]
#                          | --executar --disco /dev/X --confirmo-apagar /dev/X]
#
# Saidas: 0 ok, 1 manifesto invalido, 2 uso, 3 bloqueio no manifesto, 5 assinatura, 6 motor nao suportado.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
PLAN="$PY $RAIZ/estacao/instalador/decisao/beta_plan.py"

MANIFESTO=""; TENANT=""; MAQUINA=""; DESTINO=""; SEM_ASSIN=0; IMAGEM=""
MODO=dry-run; LOOPBACK=""; TAMANHO=10G; ORIGEM=""; EXECUTOR=docker; DISCO=""; CONFIRMO=""
uso() { sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
while [ $# -gt 0 ]; do
  case "$1" in
    --manifesto) MANIFESTO=${2:?}; shift 2 ;;
    --tenant) TENANT=${2:?}; shift 2 ;;
    --maquina-id) MAQUINA=${2:?}; shift 2 ;;
    --destino) DESTINO=${2:?}; shift 2 ;;
    --aceitar-sem-assinatura) SEM_ASSIN=1; shift ;;
    --imagem) IMAGEM=${2:?}; shift 2 ;;
    --dry-run) MODO=dry-run; shift ;;
    --loopback) MODO=loopback; LOOPBACK=${2:?}; shift 2 ;;
    --tamanho) TAMANHO=${2:?}; shift 2 ;;
    --origem-arquivo) ORIGEM=${2:?}; shift 2 ;;
    --executor) EXECUTOR=${2:?}; shift 2 ;;
    --executar) MODO=executar; shift ;;
    --disco) DISCO=${2:?}; shift 2 ;;
    --confirmo-apagar) CONFIRMO=${2:?}; shift 2 ;;
    -h|--help) uso ;;
    *) echo "argumento desconhecido: $1" >&2; uso ;;
  esac
done
[ -n "$MANIFESTO" ] && [ -f "$MANIFESTO" ] || { echo "informe --manifesto ARQUIVO" >&2; uso; }
log() { echo "[instalar] $*"; }

# 1. Manifesto: esquema, hash e catalogo. Falha fechada.
$PLAN validar "$MANIFESTO" >/dev/null || { echo "manifesto invalido ou adulterado: recusado" >&2; exit 1; }
if ! B=$($PLAN bloqueios "$MANIFESTO"); then
  echo "manifesto com bloqueio, nada sera instalado:" >&2; echo "$B" >&2; exit 3
fi

# 2. Assinatura. O prototipo so DESCREVE a verificacao: sem verificador, recusa (a menos que explicitado).
eval "$($PLAN exportar-env "$MANIFESTO")"   # valores com aspas de shell, vindos de campos ja validados
ESTADO=$ASSINATURA
if [ "$ESTADO" = assinado ]; then
  if [ -n "${BETA_VERIFICADOR_ASSINATURA:-}" ]; then
    "$BETA_VERIFICADOR_ASSINATURA" "$MANIFESTO" || { echo "assinatura invalida: recusado" >&2; exit 5; }
  else
    echo "manifesto assinado, mas BETA_VERIFICADOR_ASSINATURA nao esta definido: recusado" >&2; exit 5
  fi
elif [ "$SEM_ASSIN" != 1 ]; then
  echo "manifesto sem assinatura: recusado (use --aceitar-sem-assinatura so em laboratorio)" >&2; exit 5
else
  log "AVISO: manifesto sem assinatura aceito por --aceitar-sem-assinatura (so laboratorio)"
fi

[ -n "$IMAGEM" ] || IMAGEM=$IMAGEM_MANIFESTO
log "manifesto ok: perfil=$PERFIL edicao=$EDICAO base=$BASE motor=$MOTOR hash=$(echo "$HASH" | cut -c1-12)"

# 3. Raiz de preparo: tudo que vai para o sistema instalado e montado aqui primeiro.
if [ -z "$DESTINO" ]; then
  DESTINO=$(mktemp -d "${TMPDIR:-/tmp}/beta-instalador-XXXXXX")
  trap 'rm -rf "$DESTINO"' EXIT   # so o diretorio temporario criado acima
else
  mkdir -p "$DESTINO"
fi
log "raiz de preparo: $DESTINO"

# 4. Politica da edicao: interface existente, sem reescrever.
bash "$RAIZ/estacao/politicas/instalar.sh" --edicao "$EDICAO" --destino "$DESTINO" >/dev/null
log "politica da edicao $EDICAO aplicada na raiz de preparo"

# 5. Pacote de configuracao do tenant (gerar_pacote.py) e configuracao composta da maquina (compor.py).
if [ -n "$TENANT" ]; then
  mkdir -p "$DESTINO/var/lib/estacao-beta/pacote"
  set -- --tenant "$TENANT" --saida "$DESTINO/var/lib/estacao-beta/pacote" --data-emissao "$EMITIDO"
  [ -n "$CANAL" ] && set -- "$@" --canal "$CANAL"
  $PY "$RAIZ/config/ferramentas/gerar_pacote.py" "$@" >/dev/null 2>&1 || { echo "falha ao gerar o pacote do tenant" >&2; exit 1; }
  log "pacote do tenant gerado (sem assinatura; o pipeline do tenant assina)"
  if [ -n "$MAQUINA" ]; then
    mkdir -p "$DESTINO/etc/estacao-beta"
    $PY "$RAIZ/config/ferramentas/compor.py" --tenant "$TENANT" --maquina "$MAQUINA" --formato json > "$DESTINO/etc/estacao-beta/config-composta.json"
    log "configuracao composta da maquina $MAQUINA gravada"
  fi
fi

# 6. Manifesto, perfil e inventario.
mkdir -p "$DESTINO/etc/estacao-beta" "$DESTINO/var/lib/estacao-beta/inventario"
cp "$MANIFESTO" "$DESTINO/etc/estacao-beta/instalacao.manifesto.json"
$PLAN registro-perfil "$MANIFESTO" > "$DESTINO/var/lib/estacao-beta/inventario/perfil.json"
log "perfil $PERFIL gravado no inventario local ($HASH)"

# 7. Motor da base.
case "$MOTOR" in
  bootc) ;;
  *) log "motor '$MOTOR' (base $BASE) nao implementado neste prototipo (preseed do Debian Installer: ver ESTUDO.md)"; exit 6 ;;
esac

# Comando bootc. O bootc roda de DENTRO da imagem que sera instalada (por isso o "run IMAGEM").
# Opcoes conferidas em bootc 1.17.1 (to-disk --help): --filesystem, --via-loopback, --source-imgref.
case "$MODO" in
  dry-run)
    log "[dry-run] comando que seria executado na midia de instalacao:"
    echo "  podman run --rm --privileged --pid=host -v /dev:/dev -v /var/lib/containers:/var/lib/containers \\"
    echo "    --security-opt label=type:unconfined_t $IMAGEM bootc install to-disk --filesystem $FS <DISCO>"
    log "[dry-run] arquivos preparados para o sistema instalado:"
    (cd "$DESTINO" && find etc var -type f | sort | sed 's/^/    /' | head -40)
    log "[dry-run] nenhum disco foi tocado e o bootc nao foi executado"
    ;;
  loopback)
    command -v "$EXECUTOR" >/dev/null 2>&1 || { echo "$EXECUTOR nao encontrado" >&2; exit 2; }
    DIR=$(cd "$(dirname "$LOOPBACK")" && pwd); NOME=$(basename "$LOOPBACK")
    ORIG_ARG=""
    if [ -n "$ORIGEM" ]; then
      [ "$(cd "$(dirname "$ORIGEM")" && pwd)" = "$DIR" ] || { echo "--origem-arquivo precisa estar no mesmo diretorio de --loopback" >&2; exit 2; }
      ORIG_ARG="--source-imgref oci-archive:/out/$(basename "$ORIGEM")"
    fi
    log "bootc to-disk --via-loopback em conteiner $EXECUTOR ($TAMANHO, $DIR/$NOME); nenhum disco real e tocado"
    "$EXECUTOR" run --rm --privileged -v /dev:/dev -v "$DIR:/out" "$IMAGEM" sh -c \
      "truncate -s $TAMANHO /out/$NOME && bootc install to-disk --via-loopback --filesystem $FS $ORIG_ARG /out/$NOME"
    ;;
  executar)
    [ -n "$DISCO" ] && [ "$DISCO" = "$CONFIRMO" ] || { echo "--executar exige --disco X e --confirmo-apagar X iguais" >&2; exit 2; }
    log "[humano] INSTALANDO em $DISCO: apaga o disco inteiro"
    podman run --rm --privileged --pid=host -v /dev:/dev -v /var/lib/containers:/var/lib/containers \
      --security-opt label=type:unconfined_t "$IMAGEM" bootc install to-disk --filesystem "$FS" "$DISCO"
    log "falta (nao verificado): copiar $DESTINO/etc e /var para o deployment (bootc install mount) ou entrega no primeiro boot"
    ;;
esac
