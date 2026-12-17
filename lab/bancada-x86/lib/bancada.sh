# lib/bancada.sh: funcoes comuns dos modulos da bancada (JSONL beta.bancada/v1, confirmacoes, requisitos).
# Uso, no inicio de cada modulo:
#   AQUI=$(cd "$(dirname "$0")" && pwd); . "$AQUI/../lib/bancada.sh"
#   b_inicio "02-politicas-sistema" "$0"     # le o cabecalho "bancada-*", checa requisitos, abre o JSONL
#   b_teste id ok|falha|pulado|info "descricao" [esperado] [obtido] [motivo]
#   b_humano passo id "descricao" "criterio de sucesso"
#   b_medida nome valor unidade ["chave=valor;chave=valor"]
#   b_fim                                    # resumo e codigo de saida (1 se houve falha)
# So POSIX sh e utilitarios comuns (awk, sed, tr). Sem jq. Sem Docker.

BANCADA_DIR=$(cd "$(dirname "${BASH_SOURCE:-$0}")/.." 2>/dev/null && pwd)
BANCADA_RAIZ=$(cd "$BANCADA_DIR/../.." && pwd)
. "$BANCADA_DIR/lib/ambiente.sh"

b_agora() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# Identificador da execucao: o mesmo para todos os modulos de uma rodada.
b_execucao() {
  if [ -n "${BANCADA_EXECUCAO:-}" ]; then return 0; fi
  _base=${BANCADA_SAIDA_BASE:-$BANCADA_DIR/saida}
  mkdir -p "$_base"
  if [ -s "$_base/.atual" ] && [ -z "${BANCADA_NOVA:-}" ]; then BANCADA_EXECUCAO=$(cat "$_base/.atual")
  else
    BANCADA_EXECUCAO="$(date -u +%Y%m%dT%H%M%SZ)"
    printf '%s\n' "$BANCADA_EXECUCAO" > "$_base/.atual"
  fi
  export BANCADA_EXECUCAO
}

# Remove do texto o que identificaria uma pessoa ou maquina: hostname, usuario, e-mail, MAC, /home/<nome>.
b_sanear() {
  _h=$(hostname 2>/dev/null || true); _hs=${_h%%.*}
  _u=${SUDO_USER:-${USER:-$(id -un 2>/dev/null || true)}}
  _sedh=""; _sedu=""
  [ "${#_h}" -ge 3 ] && _sedh="s/$(printf '%s' "$_h" | sed 's/[][\.*^$/]/\\&/g')/<host>/g; s/$(printf '%s' "$_hs" | sed 's/[][\.*^$/]/\\&/g')/<host>/g;"
  case "$_u" in ""|root|comum|ti|betacomum|betati) ;; *) [ "${#_u}" -ge 3 ] && _sedu="s/$(printf '%s' "$_u" | sed 's/[][\.*^$/]/\\&/g')/<usuario>/g;" ;; esac
  sed -E "$_sedh $_sedu
    s#/(home|Users)/(betacomum|betati|comum|ti)([/ \"'\$]|\$)#/\\1/\\2\\3#g;
    s#/(home|Users)/[^/ \"'<>]+#/\\1/<usuario>#g;
    s#/home/<usuario>/<usuario>#/home/<usuario>#g;
    s/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}/<email>/g;
    s/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g"
}

# Texto -> literal JSON entre aspas (sanitizado, sem controles, no maximo $2 bytes, padrao 500).
b_json_str() {
  _max=${2:-500}
  printf '%s' "$1" | head -c "$_max" | { if command -v iconv >/dev/null 2>&1; then iconv -c -f UTF-8 -t UTF-8 2>/dev/null; else cat; fi; } \
    | LC_ALL=C tr -d '\000-\010\013-\037\177' | b_sanear \
    | awk 'BEGIN{printf "\""} {gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); gsub(/\t/,"\\t"); if (NR>1) printf "\\n"; printf "%s",$0} END{printf "\""}'
}

b_ambiente_json() {
  _bool() { [ "$1" = 1 ] && printf true || printf false; }
  printf '{"arquitetura":%s,"kernel":%s,"cpu_modelo":%s,"cpu_nucleos":%s,"nivel_x86_64":%s,"ram_mb":%s,"disco_livre_gb":%s,"virtualizacao":%s,"kvm":%s,"motor":"%s","distro":%s,"uefi":%s,"secure_boot":"%s","tpm":"%s","root":%s,"systemd":%s,"sessao_grafica":%s}' \
    "$(b_json_str "$AMB_ARQ")" "$(b_json_str "$AMB_KERNEL")" "$(b_json_str "$AMB_CPU_MODELO")" "${AMB_CPU_NUCLEOS:-0}" "$AMB_X86_NIVEL" \
    "$AMB_RAM_MB" "$AMB_DISCO_LIVRE_GB" "$(b_json_str "$AMB_VIRT")" "$(_bool "$AMB_KVM")" "$AMB_MOTOR" "$(b_json_str "$AMB_DISTRO")" \
    "$(_bool "$AMB_UEFI")" "$AMB_SECUREBOOT" "$AMB_TPM" "$(_bool "$AMB_ROOT")" "$(_bool "$AMB_SYSTEMD")" "$(_bool "$AMB_SESSAO_GRAFICA")"
}

b__linha_base() { # tipo
  printf '{"esquema":"beta.bancada/v1","tipo":"%s","execucao":"%s","modulo":"%s","data_utc":"%s"' "$1" "$BANCADA_EXECUCAO" "$B_MOD" "$(b_agora)"
}

b_emite() { printf '%s\n' "$1" >> "$B_ARQ"; }

# Le "# bancada-CHAVE: valor" do proprio modulo.
b_cab() { sed -n "s/^# bancada-$2: *//p" "$1" | head -1; }

b_inicio() { # modulo caminho-do-script
  B_MOD=$1; B_SCRIPT=${2:-$0}
  B_N_OK=0; B_N_FALHA=0; B_N_PULADO=0; B_N_INFO=0; B_N_HUMANO=0
  amb_detectar
  b_execucao
  BANCADA_SAIDA=${BANCADA_SAIDA:-${BANCADA_SAIDA_BASE:-$BANCADA_DIR/saida}/$BANCADA_EXECUCAO}
  B_DIR=$BANCADA_SAIDA/$B_MOD
  mkdir -p "$B_DIR"
  B_ARQ=$BANCADA_SAIDA/$B_MOD.jsonl
  : > "$B_ARQ"
  b_emite "$(b__linha_base ambiente),\"ambiente\":$(b_ambiente_json)}"
  echo "== $B_MOD: $(b_cab "$B_SCRIPT" titulo)"
  echo "   resultados: ${B_ARQ#$BANCADA_RAIZ/}"
  b_requisitos "$B_SCRIPT"
}

# Confere "bancada-requer" e "bancada-comandos". Falta de requisito => registra "pulado" e sai do modulo.
b_requisitos() {
  _falta=""
  for _t in $(b_cab "$1" requer); do
    amb_atende "$_t" || _falta="$_falta${_falta:+; }$(amb_ajuda_token "$_t")"
  done
  for _c in $(b_cab "$1" comandos); do
    command -v "$_c" >/dev/null 2>&1 || _falta="$_falta${_falta:+; }falta o comando '$_c'"
  done
  if [ -n "$_falta" ]; then
    b_teste "requisitos" pulado "Requisitos do modulo $B_MOD" "" "" "$_falta"
    echo "   modulo nao executado: $_falta"
    b_fim 0
    exit 0
  fi
}

b_teste() { # id resultado descricao [esperado obtido motivo]
  _id=$(printf '%s' "$1" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9._\n-' '-' | cut -c1-100); _res=$2; _desc=$3; _esp=${4:-}; _obt=${5:-}; _mot=${6:-}
  _l="$(b__linha_base teste),\"teste\":\"$_id\",\"descricao\":$(b_json_str "$_desc" 380),\"resultado\":\"$_res\""
  [ -n "$_esp" ] && _l="$_l,\"esperado\":$(b_json_str "$_esp" 380)"
  [ -n "$_obt" ] && _l="$_l,\"obtido\":$(b_json_str "$_obt" 580)"
  [ "$_res" = pulado ] && [ -z "$_mot" ] && _mot="sem motivo informado"
  [ -n "$_mot" ] && _l="$_l,\"motivo\":$(b_json_str "$_mot" 380)"
  b_emite "$_l}"
  case "$_res" in
    ok) B_N_OK=$((B_N_OK+1)); printf '  [ OK    ] %s\n' "$_desc" ;;
    falha) B_N_FALHA=$((B_N_FALHA+1)); printf '  [ FALHA ] %s%s\n' "$_desc" "${_obt:+ (obtido: $(printf '%s' "$_obt" | head -c 120))}" ;;
    pulado) B_N_PULADO=$((B_N_PULADO+1)); printf '  [ PULOU ] %s: %s\n' "$_desc" "$_mot" ;;
    info) B_N_INFO=$((B_N_INFO+1)); printf '  [ info  ] %s%s\n' "$_desc" "${_obt:+: $(printf '%s' "$_obt" | head -c 120)}" ;;
  esac
}

# Compara esperado e obtido: ok se iguais, falha se diferentes.
b_confere() { # id descricao esperado obtido
  if [ "$3" = "$4" ]; then b_teste "$1" ok "$2" "$3" "$4"; else b_teste "$1" falha "$2" "$3" "$4"; fi
}

b_humano() { # passo id descricao criterio
  _l="$(b__linha_base teste),\"teste\":\"$2\",\"descricao\":$(b_json_str "$3" 380),\"resultado\":\"humano\",\"criterio\":$(b_json_str "$4" 380),\"passo\":$1"
  b_emite "$_l}"
  B_N_HUMANO=$((B_N_HUMANO+1))
  printf '  [HUMANO ] passo %s: %s\n            criterio de sucesso: %s\n' "$1" "$3" "$4"
}

b__contexto() { # "k=v;k=v" -> pares JSON (numeros ficam numeros)
  printf '%s\n' "$1" | tr ';' '\n' | while IFS='=' read -r _k _v; do
    [ -n "$_k" ] || continue
    if printf '%s' "$_v" | grep -Eq '^-?[0-9]+(\.[0-9]+)?$'; then printf '%s:%s\n' "$(b_json_str "$_k" 60)" "$_v"
    else printf '%s:%s\n' "$(b_json_str "$_k" 60)" "$(b_json_str "$_v" 120)"; fi
  done | paste -sd, -
}

b_medida() { # nome valor unidade [k=v;k=v]
  if ! printf '%s' "$2" | grep -Eq '^-?[0-9]+(\.[0-9]+)?$'; then b_teste "medida-$1" info "Medida $1 sem valor numerico" "" "valor='$2'"; return; fi
  _l="$(b__linha_base medida),\"nome\":\"$1\",\"valor\":$2,\"unidade\":$(b_json_str "$3" 18)"
  if [ -n "${4:-}" ]; then
    _ctx=$(b__contexto "$4")
    _l="$_l,\"contexto\":{$_ctx}"
  fi
  b_emite "$_l}"
  printf '  [medida ] %s = %s %s%s\n' "$1" "$2" "$3" "${4:+ ($4)}"
}

b_fim() { # [codigo-fixo]
  echo "   resumo $B_MOD: ok=$B_N_OK falha=$B_N_FALHA pulado=$B_N_PULADO info=$B_N_INFO humano=$B_N_HUMANO"
  if [ -n "${1:-}" ]; then return "$1"; fi
  [ "$B_N_FALHA" -eq 0 ]
}

# --- seguranca ---------------------------------------------------------------------------------

b_exigir_root() { [ "$AMB_ROOT" = 1 ]; }

# Confirmacao para modulos que alteram /etc, rede ou montagens. Devolve 0 so se a pessoa confirmou.
# Automacao dentro de uma VM descartavel: BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL (VM) ou
# SIM-DESCARTAVEL-FISICA (maquina fisica). Sem terminal e sem a variavel, recusa.
b_confirmar_descartavel() { # "o que sera alterado"
  _fis=0; case "$AMB_VIRT" in none|"") _fis=1 ;; esac
  cat >&2 <<AVISO

  ############################################################################
  #  ATENCAO: este modulo ALTERA O SISTEMA desta maquina.                    #
  #  Rode somente em MAQUINA VIRTUAL ou maquina DESCARTAVEL (sem dados).     #
  ############################################################################
  O que sera alterado: $1
  Ambiente detectado: virtualizacao=$AMB_VIRT distro=$AMB_DISTRO
  O modulo diz, ao terminar, como desfazer o que alterou (quando houver o que desfazer).

AVISO
  [ "$_fis" = 1 ] && echo "  Esta parece ser uma MAQUINA FISICA (nenhum hipervisor detectado)." >&2
  if [ "$_fis" = 0 ] && [ "${BETA_BANCADA_CONFIRMO:-}" = SIM-DESCARTAVEL ]; then return 0; fi
  if [ "${BETA_BANCADA_CONFIRMO:-}" = SIM-DESCARTAVEL-FISICA ]; then return 0; fi
  if [ ! -t 0 ]; then echo "  Sem terminal para confirmar. Para automatizar numa VM: BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL" >&2; return 1; fi
  if [ "$_fis" = 1 ]; then _frase="MAQUINA FISICA DESCARTAVEL"; else _frase="VM DESCARTAVEL"; fi
  printf '  Para continuar, digite exatamente "%s" (qualquer outra coisa cancela): ' "$_frase" >&2
  read -r _r
  [ "$_r" = "$_frase" ]
}

# Caminho do repositorio para os scripts irmaos (sempre derivado da posicao deste arquivo).
b_repo() { printf '%s/%s' "$BANCADA_RAIZ" "$1"; }

# Relogio de seguranca: roda "$@" em segundo plano apos N segundos (ex.: parar um servico que bloqueia a maquina).
b_vigia() { # segundos comando...
  _n=$1; shift
  ( sleep "$_n"; "$@" ) >/dev/null 2>&1 &
  B_VIGIA_PID=$!
}
b_vigia_cancela() { [ -n "${B_VIGIA_PID:-}" ] && kill "$B_VIGIA_PID" 2>/dev/null; B_VIGIA_PID=""; }
