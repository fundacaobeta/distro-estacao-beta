#!/bin/sh
# Agente de pull de referencia (plan.md 3.5, passos 2 a 7): baixa, confere assinatura e hash,
# aplica de forma atomica e volta ao pacote anterior se a aplicacao ou a saude falhar.
# Referencia minima para testar o contrato; o agente de producao e o BETA Agente (Rust).
#
#   puxar.sh --tenant SLUG --canal dev|piloto|estavel --fundacao-pub FILE --estado PASTA \
#            --espelho-tenant BASE --espelho-fundacao BASE \
#            [--simular CMD] [--aplicar CMD] [--saude CMD] [--guardar N] [--agora ISO]
#
# BASE e uma URL https:// (curl) ou uma pasta/file:// local. Layout esperado:
#   espelho-fundacao/revogacao.json(.minisig) e autorizacao-SLUG.json(.minisig)
#   espelho-tenant/canais/CANAL.json(.minisig) e pacote-HASH.tar.zst|gz(.minisig)
# CMD recebe a pasta do pacote verificado como primeiro argumento (ex.: o Ansible local).
# Estado em PASTA: versoes/HASH, atual -> versoes/HASH, anterior, meta/, emitido_em,
# revogacao.serial, relato.json (hash, resultado e hora; sem nome de usuario).
#
# Saidas: 0 aplicado ou nada novo | 1 uso | 2 recusado pela verificacao (nada mudou)
#         3 falha ao simular ou aplicar (voltou ao anterior) | 4 sem rede e sem cache valido | 5 outro puxar em curso
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
PY=${BETA_PYTHON:-python3}
VERIF="$PY $AQUI/verificar.py"

tenant=""; canal=""; fpub=""; estado=""; esp_t=""; esp_f=""; simular=""; aplicar=""; saude=""; guardar=5; agora=""
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || { echo "puxar: falta valor para $1" >&2; exit 1; }
  case "$1" in
    --tenant) tenant=$2 ;; --canal) canal=$2 ;; --fundacao-pub) fpub=$2 ;; --estado) estado=$2 ;;
    --espelho-tenant) esp_t=$2 ;; --espelho-fundacao) esp_f=$2 ;;
    --simular) simular=$2 ;; --aplicar) aplicar=$2 ;; --saude) saude=$2 ;; --guardar) guardar=$2 ;; --agora) agora=$2 ;;
    *) echo "puxar: opcao desconhecida: $1" >&2; exit 1 ;;
  esac
  shift 2
done
[ -n "$tenant" ] && [ -n "$canal" ] && [ -n "$fpub" ] && [ -n "$estado" ] && [ -n "$esp_t" ] && [ -n "$esp_f" ] || {
  echo "puxar: faltam opcoes (veja o cabecalho de $0)" >&2; exit 1; }
case "$tenant$canal" in *[!a-z0-9-]*) echo "puxar: tenant e canal so aceitam a-z, 0-9 e hifen" >&2; exit 1 ;; esac
case "$guardar" in ''|*[!0-9]*) echo "puxar: --guardar deve ser numero" >&2; exit 1 ;; esac
opt_agora=""; [ -n "$agora" ] && opt_agora="--agora $agora"

mkdir -p "$estado/versoes" "$estado/meta"
mkdir "$estado/.trava" 2>/dev/null || { echo "puxar: outro puxar em curso (ou $estado/.trava ficou de uma queda)" >&2; exit 5; }
tmp=$(mktemp -d "$estado/tmp.XXXXXX")
trap 'rmdir "$estado/.trava" 2>/dev/null || true; rm -rf "$tmp"' EXIT

hora() { if [ -n "$agora" ]; then echo "$agora"; else date -u +%Y-%m-%dT%H:%M:%SZ; fi; }
relato() { # resultado hash detalhe
  printf '{"hash": "%s", "hora": "%s", "resultado": "%s", "tenant": "%s"}\n' "$2" "$(hora)" "$1" "$tenant" > "$estado/relato.json"
  echo "puxar: $1 ${2:+($2)} ${3:-}"
}

buscar() { # BASE caminho-relativo destino
  case "$1" in
    https://*) curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --max-time 120 \
                    --max-filesize 536870912 -o "$3" "$1/$2" ;;
    http://*) echo "puxar: http sem TLS recusado" >&2; return 1 ;;
    file://*) cp "${1#file://}/$2" "$3" ;;
    *) cp "$1/$2" "$3" ;;
  esac
}

# 1. metadados da Fundacao primeiro (revogacao e autorizacao); sem rede, usa o cache enquanto valido
mkdir -p "$tmp/meta" "$tmp/canais"
for f in revogacao.json revogacao.json.minisig "autorizacao-$tenant.json" "autorizacao-$tenant.json.minisig"; do
  buscar "$esp_f" "$f" "$tmp/meta/$f" 2>/dev/null || { rm -f "$tmp/meta/$f"; }
done
meta="$tmp/meta"
if [ ! -s "$meta/revogacao.json.minisig" ] || [ ! -s "$meta/autorizacao-$tenant.json.minisig" ]; then
  if [ -s "$estado/meta/revogacao.json.minisig" ] && [ -s "$estado/meta/autorizacao-$tenant.json.minisig" ]; then
    echo "puxar: sem acesso a Fundacao; usando metadados em cache (valem enquanto nao expirarem)" >&2
    meta="$estado/meta"
  else
    relato "sem-rede" "" "sem metadados da Fundacao e sem cache"; exit 4
  fi
fi

serial=0; [ -f "$estado/revogacao.serial" ] && serial=$(cat "$estado/revogacao.serial")
visto=""; [ -f "$estado/emitido_em" ] && visto=$(cat "$estado/emitido_em")
opt_visto=""; [ -n "$visto" ] && opt_visto="--emitido-em-visto $visto"

# 2. ponteiro do canal
if ! buscar "$esp_t" "canais/$canal.json" "$tmp/canais/$canal.json" ||
   ! buscar "$esp_t" "canais/$canal.json.minisig" "$tmp/canais/$canal.json.minisig"; then
  relato "sem-rede" "" "canal inacessivel"; exit 4
fi
# shellcheck disable=SC2086
if ! info=$($VERIF cadeia --fundacao-pub "$fpub" --meta "$meta" --tenant "$tenant" --canal "$canal" \
      --canal-arquivo "$tmp/canais/$canal.json" --serial-visto "$serial" $opt_visto $opt_agora 2>"$tmp/erro"); then
  cat "$tmp/erro" >&2; relato "recusado" "" "$(tr '\n' ' ' < "$tmp/erro")"; exit 2
fi
hash=$(printf '%s' "$info" | sed -n 's/.*"pacote": "\([0-9a-f]\{64\}\)".*/\1/p')
emitido=$(printf '%s' "$info" | sed -n 's/.*"emitido_em": "\([^"]*\)".*/\1/p')
novo_serial=$(printf '%s' "$info" | sed -n 's/.*"serial_revogacao": \([0-9]*\).*/\1/p')
[ -n "$hash" ] || { relato "recusado" "" "ponteiro sem hash"; exit 2; }

atual=""; [ -L "$estado/atual" ] && atual=$(basename "$(readlink "$estado/atual")")
if [ "$atual" = "$hash" ]; then
  [ "$meta" = "$tmp/meta" ] && cp "$tmp"/meta/* "$estado/meta/" && echo "$novo_serial" > "$estado/revogacao.serial"
  relato "sem-novidade" "$hash"; exit 0
fi

# 3. pacote (so agora, porque o hash mudou) e verificacao completa antes de tocar no estado
pacote=""
for ext in tar.zst tar.gz; do
  if buscar "$esp_t" "pacote-$hash.$ext" "$tmp/pacote-$hash.$ext" 2>/dev/null && buscar "$esp_t" "pacote-$hash.$ext.minisig" "$tmp/pacote-$hash.$ext.minisig" 2>/dev/null; then
    pacote="$tmp/pacote-$hash.$ext"; break
  fi
done
[ -n "$pacote" ] || { relato "sem-rede" "$hash" "pacote inacessivel"; exit 4; }
# shellcheck disable=SC2086
if ! $VERIF extrair --fundacao-pub "$fpub" --meta "$meta" --tenant "$tenant" --canal "$canal" \
      --canal-arquivo "$tmp/canais/$canal.json" --pacote "$pacote" --destino "$tmp/novo" \
      --serial-visto "$serial" $opt_visto $opt_agora >/dev/null 2>"$tmp/erro"; then
  cat "$tmp/erro" >&2; relato "recusado" "$hash" "$(tr '\n' ' ' < "$tmp/erro")"; exit 2
fi
[ -d "$estado/versoes/$hash" ] || mv "$tmp/novo" "$estado/versoes/$hash"
touch "$estado/versoes/$hash"

# 4. simulacao (passo 4): se falhar, nao aplica
if [ -n "$simular" ] && ! sh -c "$simular \"\$1\"" _ "$estado/versoes/$hash"; then
  relato "simulacao-falhou" "$hash" "nada foi aplicado; pede aprovacao"; exit 3
fi

# 5. troca atomica do link `atual`; guarda o anterior para voltar
anterior=""; [ -L "$estado/atual" ] && anterior=$(readlink "$estado/atual")
[ -z "$anterior" ] || $VERIF trocar --link "$estado/anterior" --alvo "$anterior"
$VERIF trocar --link "$estado/atual" --alvo "versoes/$hash"

voltar() {
  if [ -n "$anterior" ]; then $VERIF trocar --link "$estado/atual" --alvo "$anterior"; else rm -f "$estado/atual"; fi
}
# 6. aplicacao e saude (passos 5 e 6); qualquer falha volta ao pacote anterior (passo 6)
if [ -n "$aplicar" ] && ! sh -c "$aplicar \"\$1\"" _ "$estado/versoes/$hash"; then
  voltar; relato "aplicacao-falhou-voltou" "$hash" "voltou para ${anterior:-nenhum}"; exit 3
fi
if [ -n "$saude" ] && ! sh -c "$saude \"\$1\"" _ "$estado/versoes/$hash"; then
  # reaplica o anterior para a maquina nao ficar com o pacote ruim
  voltar
  if [ -n "$aplicar" ] && [ -n "$anterior" ]; then sh -c "$aplicar \"\$1\"" _ "$estado/$anterior" || true; fi
  relato "saude-falhou-voltou" "$hash" "voltou para ${anterior:-nenhum}"; exit 3
fi

# 7. sucesso: so agora avanca a marca d'agua (nao aceita ponteiro mais antigo) e guarda os metadados
echo "$emitido" > "$estado/emitido_em"
echo "$novo_serial" > "$estado/revogacao.serial"
[ "$meta" = "$tmp/meta" ] && cp "$tmp"/meta/* "$estado/meta/"
# guarda so as N versoes mais recentes (alem de atual e anterior); nomes sao sempre hash de 64 hex
alvo_anterior=""; [ -n "$anterior" ] && alvo_anterior=$(basename "$anterior")
i=0
# shellcheck disable=SC2045  # os nomes sao hashes hexadecimais (sem espacos); ordem por data de uso
for d in $(ls -t "$estado/versoes"); do
  i=$((i + 1))
  [ "$i" -gt "$guardar" ] || continue
  [ "$d" != "$hash" ] && [ "$d" != "$alvo_anterior" ] || continue
  case "$d" in *[!0-9a-f]*) continue ;; esac
  [ "${#d}" -eq 64 ] && rm -rf "$estado/versoes/$d"
done
relato "aplicado" "$hash"
