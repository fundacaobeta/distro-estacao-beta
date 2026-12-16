#!/bin/sh
# Segredos do tenant com SOPS + age (plan.md 3.7, classe A). Veja config/assinatura/README.md.
#
#   segredos.sh gerar-chave ARQUIVO.agekey      cria a chave age (so o dono le); imprime a chave PUBLICA
#   segredos.sh iniciar TENANT_DIR PUB [PUB...] escreve TENANT_DIR/.sops.yaml com os destinatarios
#                                               (a chave do runner do CI e a da guarda dupla)
#   segredos.sh definir TENANT_DIR sops://arq/chave   le o valor da ENTRADA PADRAO, cria ou atualiza
#   segredos.sh ler TENANT_DIR sops://arq/chave       decifra para a saida (precisa de SOPS_AGE_KEY_FILE)
#   segredos.sh editar TENANT_DIR ARQ                 abre segredos/ARQ.sops.yaml no $EDITOR, decifrado
#   segredos.sh rotacionar TENANT_DIR                 reaplica os destinatarios do .sops.yaml a todos os arquivos
#   segredos.sh checar TENANT_DIR                     confere as referencias do tenant (sem a chave privada)
#
# O valor nunca vai por argumento de linha de comando (apareceria na lista de processos).
# Variavel BETA_PYTHON escolhe o Python (padrao: python3).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
PY=${BETA_PYTHON:-python3}
erro() { echo "segredos: $*" >&2; exit 1; }
precisa() { command -v "$1" >/dev/null 2>&1 || erro "$1 nao encontrado (veja config/assinatura/README.md)"; }

cmd=${1:-}; [ -n "$cmd" ] || erro "uso: segredos.sh gerar-chave|iniciar|definir|ler|editar|rotacionar|checar ..."
shift
case "$cmd" in
  gerar-chave)
    [ $# -eq 1 ] || erro "uso: segredos.sh gerar-chave ARQUIVO.agekey"
    precisa age-keygen
    [ ! -e "$1" ] || erro "$1 ja existe; nao sobrescrevo chave"
    mkdir -p "$(dirname "$1")"
    umask 077
    # Chave classica X25519 enquanto o age das bases nao for >= 1.3 (o padrao novo e hibrido pos-quantico).
    if age-keygen -h 2>&1 | grep -q -- '-pq'; then age-keygen -pq=false -o "$1" 2>/dev/null; else age-keygen -o "$1" 2>/dev/null; fi
    age-keygen -y "$1"
    ;;
  iniciar)
    [ $# -ge 2 ] || erro "uso: segredos.sh iniciar TENANT_DIR PUB [PUB...]"
    t=$1; shift
    for r in "$@"; do case "$r" in age1*) ;; *) erro "destinatario invalido (esperado age1...): nao e uma chave publica age" ;; esac; done
    mkdir -p "$t/segredos"
    lista=$(printf '%s,' "$@" | sed 's/,$//')
    {
      printf '%s\n' "# Destinatarios age dos segredos do tenant. So chaves PUBLICAS."
      printf '%s\n' "creation_rules:"
      printf '%s\n' '  - path_regex: segredos/.*\.sops\.yaml$'
      printf '%s\n' "    age: >-"
      printf '%s\n' "      $lista"
    } > "$t/.sops.yaml"
    echo "$t/.sops.yaml"
    ;;
  definir)
    [ $# -eq 2 ] || erro "uso: segredos.sh definir TENANT_DIR sops://arq/chave   (valor na entrada padrao)"
    precisa sops
    t=$1; info=$("$PY" "$AQUI/refs.py" caminho "$2") || exit 1
    arq=$(printf '%s\n' "$info" | sed -n 1p); sp=$(printf '%s\n' "$info" | sed -n 2p)
    [ -f "$t/.sops.yaml" ] || erro "falta $t/.sops.yaml (rode: segredos.sh iniciar)"
    alvo="$t/segredos/$arq"; mkdir -p "$t/segredos"
    valor=$("$PY" -c 'import json,sys; print(json.dumps(sys.stdin.read().rstrip("\n")))')
    if [ -f "$alvo" ]; then
      ( cd "$t" && sops set "segredos/$arq" "$sp" "$valor" )
    else
      "$PY" - "$alvo" "$sp" "$valor" <<'PYEOF'
import json, re, sys
alvo, sp, valor = sys.argv[1:4]
chaves = re.findall(r'\["([^"]+)"\]', sp)
doc = json.loads(valor)
for c in reversed(chaves):
    doc = {c: doc}
open(alvo, "w", encoding="utf-8").write(json.dumps(doc) + "\n")  # JSON e YAML valido
PYEOF
      ( cd "$t" && sops encrypt -i "segredos/$arq" ) || { rm -f "$alvo"; erro "falha ao cifrar; o arquivo em claro foi removido"; }
    fi
    ;;
  ler)
    [ $# -eq 2 ] || erro "uso: segredos.sh ler TENANT_DIR sops://arq/chave"
    precisa sops
    info=$("$PY" "$AQUI/refs.py" caminho "$2") || exit 1
    arq=$(printf '%s\n' "$info" | sed -n 1p); sp=$(printf '%s\n' "$info" | sed -n 2p)
    ( cd "$1" && sops decrypt --extract "$sp" "segredos/$arq" )
    ;;
  editar)
    [ $# -eq 2 ] || erro "uso: segredos.sh editar TENANT_DIR ARQ"
    precisa sops
    case "$2" in *[!a-z0-9_-]*|'') erro "nome de arquivo invalido" ;; esac
    ( cd "$1" && sops edit "segredos/$2.sops.yaml" )
    ;;
  rotacionar)
    [ $# -eq 1 ] || erro "uso: segredos.sh rotacionar TENANT_DIR"
    precisa sops
    for f in "$1"/segredos/*.sops.yaml; do
      [ -f "$f" ] || continue
      ( cd "$1" && sops updatekeys -y "segredos/$(basename "$f")" )
    done
    ;;
  checar)
    [ $# -eq 1 ] || erro "uso: segredos.sh checar TENANT_DIR"
    "$PY" "$AQUI/refs.py" checar "$1"
    ;;
  *) erro "subcomando desconhecido: $cmd" ;;
esac
