#!/usr/bin/env bash
# Mede as imagens construidas por construir.sh e acrescenta linhas JSONL ao arquivo de resultados.
# Esquema: ver README.md, secao "Esquema do JSONL" (uma linha por base e por rodada).
#
# Uso: ./medir.sh [fedora-bootc] [alma-atomic] [debian]
#
# Variaveis (opcionais):
#   RODADA        identificador da rodada (padrao: rodada-1)
#   RESULTADO     arquivo JSONL de saida (padrao: ./resultados/$RODADA.jsonl)
#   PLATAFORMA, PREFIXO, SAIDA, MOTOR   iguais aos de construir.sh
#   PACOTE_EXTRA  pacote da atualizacao simulada (padrao: htop)
#   PULAR_INCREMENTAL=1   nao refaz o build com um pacote a mais
# Compativel com bash 3.2 (macOS) e bash 5.
# Requer: jq e a imagem ROTULO=base ja construida.
set -euo pipefail

aqui=$(cd "$(dirname "$0")" && pwd)
RODADA=${RODADA:-rodada-1}
RESULTADO=${RESULTADO:-$aqui/resultados/$RODADA.jsonl}
PLATAFORMA=${PLATAFORMA:-linux/arm64}
PREFIXO=${PREFIXO:-beta-proto}
SAIDA=${SAIDA:-$aqui/saida}
MOTOR=${MOTOR:-docker}
PACOTE_EXTRA=${PACOTE_EXTRA:-htop}
PULAR_INCREMENTAL=${PULAR_INCREMENTAL:-0}
command -v jq >/dev/null || { echo "jq e necessario" >&2; exit 2; }

mkdir -p "$(dirname "$RESULTADO")"
alvos=("$@")
[ ${#alvos[@]} -eq 0 ] && alvos=(fedora-bootc alma-atomic debian)

# Ids de camadas (diffids), uma por linha, da mais antiga para a mais nova.
camadas() { "$MOTOR" image inspect "$1" --format '{{range .RootFS.Layers}}{{println .}}{{end}}' | sed '/^$/d'; }

contar_pacotes() {
  "$MOTOR" run --rm --platform "$PLATAFORMA" --entrypoint sh "$1" -c \
    'if command -v rpm >/dev/null; then rpm -qa | wc -l; else dpkg-query -f ".\n" -W | wc -l; fi' | tr -d ' \r'
}

for nome in "${alvos[@]}"; do
  base="$PREFIXO/$nome:base"
  incr="$PREFIXO/$nome:incr"
  read -r res_build tempo_build plat_build <"$SAIDA/$nome.base.tempo" || { res_build=desconhecido; tempo_build=null; plat_build=$PLATAFORMA; }

  if [ "$res_build" != ok ]; then
    erro=$(tail -n 15 "$SAIDA/$nome.base.log" 2>/dev/null | tr '\n' ' ' | cut -c1-600)
    jq -nc --arg r "$RODADA" --arg b "$nome" --arg p "$plat_build" --arg e "$erro" --argjson t "${tempo_build:-null}" \
      '{rodada:$r,data_utc:(now|todate),base:$b,plataforma:$p,build:"falha",tempo_build_s:$t,erro:$e}' >>"$RESULTADO"
    echo "$nome: build falhou, registrado"
    continue
  fi

  tamanho=$("$MOTOR" image inspect "$base" --format '{{.Size}}')
  ncam=$(camadas "$base" | wc -l | tr -d ' ')
  npac=$(contar_pacotes "$base")
  if "$MOTOR" run --rm --entrypoint sh "$base" -c 'command -v bootc >/dev/null' 2>/dev/null; then bootc=true; else bootc=false; fi

  inc_res=null; inc_tempo=null; inc_cam=null; inc_bytes=null; inc_tam=null
  if [ "$PULAR_INCREMENTAL" != 1 ]; then
    if ROTULO=incr PACOTE_EXTRA="$PACOTE_EXTRA" PLATAFORMA="$PLATAFORMA" PREFIXO="$PREFIXO" SAIDA="$SAIDA" MOTOR="$MOTOR" \
         "$aqui/construir.sh" "$nome" >/dev/null; then
      read -r _ inc_tempo _ <"$SAIDA/$nome.incr.tempo"
      inc_res='"ok"'
      inc_tam=$("$MOTOR" image inspect "$incr" --format '{{.Size}}')
      # Camadas novas: as cujo diffid o baseline nao tem. Bytes: tamanho (sem compressao) dessas
      # camadas, lido do historico (as entradas com tamanho > 0, da mais antiga para a mais nova,
      # correspondem uma a uma as camadas). Se a contagem nao bater, registra null.
      cb=(); while IFS= read -r l; do cb+=("$l"); done < <(camadas "$base")
      ci=(); while IFS= read -r l; do ci+=("$l"); done < <(camadas "$incr")
      tam_hist=(); while IFS= read -r l; do tam_hist+=("$l"); done < <(
        "$MOTOR" history --human=false --no-trunc --format '{{.Size}}' "$incr" | awk '$1>0 {a[NR]=$1} END{for(i=NR;i>=1;i--) if(a[i]!="") print a[i]}')
      inc_cam=0; inc_bytes=0
      if [ "${#tam_hist[@]}" -ne "${#ci[@]}" ]; then inc_bytes=null; fi
      for i in "${!ci[@]}"; do
        achou=0
        for d in "${cb[@]}"; do [ "$d" = "${ci[$i]}" ] && { achou=1; break; }; done
        if [ $achou -eq 0 ]; then
          inc_cam=$((inc_cam + 1))
          [ "$inc_bytes" != null ] && inc_bytes=$((inc_bytes + tam_hist[i]))
        fi
      done
    else
      inc_res='"falha"'
    fi
  fi

  jq -nc --arg r "$RODADA" --arg b "$nome" --arg p "$plat_build" --arg pe "$PACOTE_EXTRA" \
    --argjson tb "$tempo_build" --argjson tam "$tamanho" --argjson nc "$ncam" --argjson np "$npac" \
    --argjson bootc "$bootc" --argjson ir "$inc_res" --argjson it "$inc_tempo" --argjson ic "$inc_cam" \
    --argjson ib "$inc_bytes" --argjson itam "$inc_tam" \
    '{rodada:$r,data_utc:(now|todate),base:$b,plataforma:$p,build:"ok",bootc:$bootc,
      tempo_build_s:$tb,tamanho_bytes:$tam,camadas:$nc,pacotes:$np,
      incremental:{pacote_extra:$pe,build:$ir,tempo_s:$it,camadas_novas:$ic,bytes_camadas_novas:$ib,tamanho_bytes:$itam}}' \
    >>"$RESULTADO"
  echo "$nome: medido"
done
