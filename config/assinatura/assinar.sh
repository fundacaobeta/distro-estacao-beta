#!/bin/sh
# Assinatura da cadeia Fundacao -> tenant com minisign (Ed25519). Veja README.md e ESTUDO.md.
#
#   assinar.sh gerar-chave NOME PASTA
#       Cria PASTA/NOME.key (secreta) e PASTA/NOME.pub. Pede senha, salvo BETA_SEM_SENHA=1
#       (so para testes e CI descartavel). A chave da Fundacao e a de cada tenant sao geradas assim.
#   assinar.sh autorizacao --chave-fundacao KEY --tenant SLUG --pub TENANT.pub --dias N --serial N --saida PASTA
#       Autoriza a chave do tenant (JSON assinado pela Fundacao). Saida: PASTA/autorizacao-SLUG.json(.minisig)
#   assinar.sh revogacao --chave-fundacao KEY --serial N --dias N [--revogar-chave ID]...
#                        [--proibir-pacote HASH]... [--proibir-nucleo VERSAO]... --saida PASTA
#       Lista de revogacao com validade curta. Saida: PASTA/revogacao.json(.minisig)
#   assinar.sh pacote --chave TENANT.key --tenant SLUG --saida PASTA
#       Assina cada pacote-*.tar.* e canais/*.json de PASTA (a saida de gerar_pacote.py).
#
# O comentario confiavel de cada assinatura amarra o tipo, o tenant e o hash/canal, e e
# conferido por verificar.py. Variavel BETA_PYTHON escolhe o Python (padrao: python3).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
PY=${BETA_PYTHON:-python3}
MINISIGN=${BETA_MINISIGN:-minisign}

erro() { echo "assinar: $*" >&2; exit 1; }
command -v "$MINISIGN" >/dev/null 2>&1 || erro "minisign nao encontrado (veja config/assinatura/README.md)"

# O minisign em Go 2.x cria chaves SLH-DSA por padrao; usamos Ed25519 (-E), formato classico
# que a crate Rust minisign-verify e o minisign em C tambem leem.
flag_ed25519() { if "$MINISIGN" -h 2>&1 | grep -q 'SLH-DSA'; then printf '%s' "-E"; fi; }

assinar_arquivo() { # arquivo chave comentario
  "$MINISIGN" -S -s "$2" -m "$1" -x "$1.minisig" -t "$3" -c "assinatura Estacao Beta" >/dev/null
}

cmd=${1:-}; [ -n "$cmd" ] || erro "uso: assinar.sh gerar-chave|autorizacao|revogacao|pacote ..."
shift
case "$cmd" in
  gerar-chave)
    [ $# -eq 2 ] || erro "uso: assinar.sh gerar-chave NOME PASTA"
    mkdir -p "$2"
    sem_senha=""; [ "${BETA_SEM_SENHA:-0}" = 1 ] && sem_senha="-W"
    umask 077
    # shellcheck disable=SC2046
    "$MINISIGN" -G $(flag_ed25519) $sem_senha -f -p "$2/$1.pub" -s "$2/$1.key" >/dev/null
    chmod 600 "$2/$1.key"
    echo "chave publica: $2/$1.pub"
    ;;
  autorizacao|revogacao|pacote)
    chave="" ; chave_f=""; tenant=""; pub=""; dias=""; serial=""; saida=""
    rev_chaves=""; prib_pac=""; prib_nuc=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --chave) chave=$2 ;; --chave-fundacao) chave_f=$2 ;; --tenant) tenant=$2 ;; --pub) pub=$2 ;;
        --dias) dias=$2 ;; --serial) serial=$2 ;; --saida) saida=$2 ;;
        --revogar-chave) rev_chaves="$rev_chaves --revogar-chave $2" ;;
        --proibir-pacote) prib_pac="$prib_pac --proibir-pacote $2" ;;
        --proibir-nucleo) prib_nuc="$prib_nuc --proibir-nucleo $2" ;;
        *) erro "opcao desconhecida: $1" ;;
      esac
      shift 2 || erro "falta valor para a ultima opcao"
    done
    [ -n "$saida" ] || erro "informe --saida"
    case "$cmd" in
      autorizacao)
        [ -n "$chave_f" ] && [ -n "$tenant" ] && [ -n "$pub" ] && [ -n "$dias" ] && [ -n "$serial" ] || erro "faltam opcoes (veja o cabecalho)"
        mkdir -p "$saida"
        "$PY" "$AQUI/emitir.py" autorizacao --tenant "$tenant" --pub "$pub" --dias "$dias" --serial "$serial" --saida "$saida/autorizacao-$tenant.json"
        assinar_arquivo "$saida/autorizacao-$tenant.json" "$chave_f" "beta.autorizacao/v1 tenant=$tenant"
        echo "$saida/autorizacao-$tenant.json"
        ;;
      revogacao)
        [ -n "$chave_f" ] && [ -n "$dias" ] && [ -n "$serial" ] || erro "faltam opcoes (veja o cabecalho)"
        mkdir -p "$saida"
        # shellcheck disable=SC2086
        "$PY" "$AQUI/emitir.py" revogacao --serial "$serial" --dias "$dias" $rev_chaves $prib_pac $prib_nuc --saida "$saida/revogacao.json"
        assinar_arquivo "$saida/revogacao.json" "$chave_f" "beta.revogacao/v1 serial=$serial"
        echo "$saida/revogacao.json"
        ;;
      pacote)
        [ -n "$chave" ] && [ -n "$tenant" ] || erro "informe --chave e --tenant"
        [ -d "$saida" ] || erro "pasta inexistente: $saida"
        n=0
        for f in "$saida"/pacote-*.tar.zst "$saida"/pacote-*.tar.gz; do
          [ -f "$f" ] || continue
          h=$(basename "$f" | sed 's/^pacote-\([0-9a-f]*\)\..*/\1/')
          assinar_arquivo "$f" "$chave" "beta.pacote/v1 tenant=$tenant hash=$h"
          n=$((n + 1))
        done
        for f in "$saida"/canais/*.json; do
          [ -f "$f" ] || continue
          c=$(basename "$f" .json)
          assinar_arquivo "$f" "$chave" "beta.canal/v1 tenant=$tenant canal=$c"
          n=$((n + 1))
        done
        [ "$n" -gt 0 ] || erro "nada para assinar em $saida"
        echo "$n arquivo(s) assinado(s)"
        ;;
    esac
    ;;
  *) erro "subcomando desconhecido: $cmd" ;;
esac
