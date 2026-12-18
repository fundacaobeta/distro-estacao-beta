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
#               [--aceitar-sem-assinatura] [--imagem REF] [--preseed-saida ARQ] [--disco /dev/X]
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
PRESEED_SAIDA=""; MODO=dry-run; LOOPBACK=""; TAMANHO=10G; ORIGEM=""; EXECUTOR=docker; DISCO=""; CONFIRMO=""
uso() { sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
while [ $# -gt 0 ]; do
  case "$1" in
    --manifesto) MANIFESTO=${2:?}; shift 2 ;;
    --tenant) TENANT=${2:?}; shift 2 ;;
    --maquina-id) MAQUINA=${2:?}; shift 2 ;;
    --destino) DESTINO=${2:?}; shift 2 ;;
    --aceitar-sem-assinatura) SEM_ASSIN=1; shift ;;
    --imagem) IMAGEM=${2:?}; shift 2 ;;
    --preseed-saida) PRESEED_SAIDA=${2:?}; shift 2 ;;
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

# 4. Politica da edicao: interface existente, sem reescrever. Aqui ela so e RENDERIZADA na raiz de
# preparo (confere que a edicao tem politica e mostra o que entra). No sistema instalado quem a aplica
# e o beta-firstboot, depois de validar o manifesto; por isso a entrega (passo 8) nao copia estes arquivos.
if [ "$EDICAO" = workstation ]; then
  bash "$RAIZ/estacao/politicas/instalar.sh" --edicao "$EDICAO" --perfil "$PERFIL" --destino "$DESTINO" >/dev/null
else
  bash "$RAIZ/estacao/politicas/instalar.sh" --edicao "$EDICAO" --destino "$DESTINO" >/dev/null
fi
log "politica da edicao $EDICAO renderizada na raiz de preparo (o beta-firstboot a aplica no sistema)"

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

# 6. Manifesto, selo, perfil e inventario. O contrato do caminho e /etc/estacao-beta/instalacao.json
# (ConditionPathExists da beta-firstboot.service). O selo e o sha256 do arquivo inteiro: o
# hash_configuracao nao cobre `origem`, o selo cobre. Modos: manifesto e selo 0644 (sem segredo);
# configuracao composta 0600.
mkdir -p "$DESTINO/etc/estacao-beta" "$DESTINO/var/lib/estacao-beta/inventario"
cp "$MANIFESTO" "$DESTINO/etc/estacao-beta/instalacao.json"
chmod 0644 "$DESTINO/etc/estacao-beta/instalacao.json"
if command -v sha256sum >/dev/null 2>&1; then SELO=$(sha256sum "$DESTINO/etc/estacao-beta/instalacao.json" | cut -d' ' -f1)
else SELO=$(shasum -a 256 "$DESTINO/etc/estacao-beta/instalacao.json" | cut -d' ' -f1); fi
echo "$SELO  instalacao.json" > "$DESTINO/etc/estacao-beta/instalacao.sha256"
chmod 0644 "$DESTINO/etc/estacao-beta/instalacao.sha256"
[ -f "$DESTINO/etc/estacao-beta/config-composta.json" ] && chmod 0600 "$DESTINO/etc/estacao-beta/config-composta.json"
$PLAN registro-perfil "$MANIFESTO" > "$DESTINO/var/lib/estacao-beta/inventario/perfil.json"
chmod 0644 "$DESTINO/var/lib/estacao-beta/inventario/perfil.json"
log "manifesto e selo gravados; perfil $PERFIL no inventario local ($HASH)"

# 7. Motor da base.
case "$MOTOR" in
  bootc) ;;
  preseed)
    # Debian: o preseed do debian-installer e GERADO do manifesto (preseed.py) e carrega o manifesto
    # no late_command. Gerar e inspecionar e seguro (--dry-run). Gravar ISO, PXE e instalar: [humano].
    PRESEED_ARQ=${PRESEED_SAIDA:-$DESTINO/preseed/preseed.cfg}
    mkdir -p "$(dirname "$PRESEED_ARQ")"
    set -- "$MANIFESTO" --saida "$PRESEED_ARQ"
    [ -n "$DISCO" ] && set -- "$@" --disco "$DISCO"
    $PY "$AQUI/preseed.py" "$@" || { echo "falha ao gerar o preseed" >&2; exit 1; }
    log "preseed do Debian 13 gerado do manifesto: $PRESEED_ARQ ($(wc -l < "$PRESEED_ARQ" | tr -d ' ') linhas)"
    if [ "$MODO" = dry-run ]; then
      log "[dry-run] chaves do preseed:"
      grep -v '^#' "$PRESEED_ARQ" | awk 'NF>=3 {print "    " $2}' | sort -u | head -60
      log "[dry-run] o manifesto vai no late_command para /etc/estacao-beta/instalacao.json; nenhum disco foi tocado e o instalador nao foi executado"
      exit 0
    fi
    echo "base $BASE usa preseed: so --dry-run esta pronto ([humano]: ISO remasterizada ou PXE; o instalador nao roda em conteiner). Preseed em $PRESEED_ARQ" >&2
    exit 6 ;;
  *) log "motor '$MOTOR' (base $BASE) desconhecido"; exit 6 ;;
esac

# Entrega ao sistema instalado: so etc/estacao-beta e var/lib/estacao-beta, por `bootc install mount`
# (ver entregar.sh e ESTUDO.md). A politica da edicao vem na imagem e o beta-firstboot a aplica.
ENTREGA_LISTA() { (cd "$DESTINO" && find etc/estacao-beta var/lib/estacao-beta -type f ! -name navegador.origem.json | sort | sed 's/^/    /'); }

# Comando bootc. O bootc roda de DENTRO da imagem que sera instalada (por isso o "run IMAGEM").
# Opcoes conferidas em bootc 1.17.1 (to-disk --help): --filesystem, --via-loopback, --source-imgref.
case "$MODO" in
  dry-run)
    log "[dry-run] comando que seria executado na midia de instalacao:"
    echo "  podman run --rm --privileged --pid=host -v /dev:/dev -v /var/lib/containers:/var/lib/containers \\"
    echo "    -v $DESTINO:/entrega:ro -v <motor>/entregar.sh:/entregar.sh:ro --security-opt label=type:unconfined_t \\"
    echo "    $IMAGEM sh -c 'bootc install to-disk --filesystem $FS <DISCO> && sh /entregar.sh <DISCO> /entrega'"
    log "[dry-run] arquivos que o entregar.sh poe no sistema instalado (bootc install mount):"
    ENTREGA_LISTA | head -40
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
    log "bootc to-disk --via-loopback + entrega do manifesto em conteiner $EXECUTOR ($TAMANHO, $DIR/$NOME); nenhum disco real e tocado"
    "$EXECUTOR" run --rm --privileged -v /dev:/dev -v "$DIR:/out" -v "$DESTINO:/entrega:ro" -v "$AQUI/entregar.sh:/entregar.sh:ro" "$IMAGEM" sh -c \
      "set -e; truncate -s $TAMANHO /out/$NOME && bootc install to-disk --via-loopback --filesystem $FS $ORIG_ARG /out/$NOME && sh /entregar.sh /out/$NOME /entrega"
    ;;
  executar)
    [ -n "$DISCO" ] && [ "$DISCO" = "$CONFIRMO" ] || { echo "--executar exige --disco X e --confirmo-apagar X iguais" >&2; exit 2; }
    log "[humano] INSTALANDO em $DISCO: apaga o disco inteiro"
    podman run --rm --privileged --pid=host -v /dev:/dev -v /var/lib/containers:/var/lib/containers \
      -v "$DESTINO:/entrega:ro" -v "$AQUI/entregar.sh:/entregar.sh:ro" \
      --security-opt label=type:unconfined_t "$IMAGEM" sh -c "set -e; bootc install to-disk --filesystem $FS $DISCO && sh /entregar.sh $DISCO /entrega"
    ;;
esac
