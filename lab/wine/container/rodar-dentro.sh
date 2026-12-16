#!/usr/bin/env bash
# Executa DENTRO do contêiner. Para cada app de apps.tsv: confere sha256, cria prefixo novo,
# instala em silencio, tenta abrir, espera, mede janelas e grava uma linha JSON.
# Variáveis: CACHE, SAIDA, APPS_TSV, APPS (lista separada por virgula, vazio = todos),
#            ESPERA_ABRIR (s), TEMPO_INSTALAR (s), TEMPO_BOOT (s), RODADA, PLATAFORMA
set -u
CACHE=${CACHE:-/cache}; SAIDA=${SAIDA:-/saida/rodada-${RODADA:-1}.jsonl}; APPS_TSV=${APPS_TSV:-/lab/apps.tsv}
ESPERA_ABRIR=${ESPERA_ABRIR:-60}; TEMPO_INSTALAR=${TEMPO_INSTALAR:-900}; TEMPO_BOOT=${TEMPO_BOOT:-300}
RODADA=${RODADA:-1}; PLATAFORMA=${PLATAFORMA:-linux/amd64}; APPS=${APPS:-}
WORK=${WORK:-/tmp/lab-work}; mkdir -p "$WORK" "$(dirname "$SAIDA")"; : > "$SAIDA"
export DISPLAY=:99 WINEDEBUG=${WINEDEBUG:--all,err+all} WINEDLLOVERRIDES="winemenubuilder.exe=d;mscoree=d;mshtml=d"
WINEV=$(wine --version 2>/dev/null || echo "wine-ausente")
agora() { date +%s; }

Xvfb :99 -screen 0 1280x800x24 >/dev/null 2>&1 & XPID=$!
trap 'kill $XPID 2>/dev/null' EXIT; sleep 2

linha=0
while IFS=$'\t' read -r id nome versao forn arquivo url tipo args nativo_url nativo_nota web_nota; do
  linha=$((linha+1)); [ $linha -eq 1 ] && continue
  if [ -n "$APPS" ] && ! [[ ",$APPS," == *",$id,"* ]]; then continue; fi
  log="$WORK/$id.log"; : > "$log"
  export WINEPREFIX="$WORK/prefixo-$id"; rm -rf "$WINEPREFIX"
  f="$CACHE/$arquivo"; baixado=false; sha=""
  if [ -s "$f" ]; then baixado=true; sha=$(sha256sum "$f" | cut -d' ' -f1); fi
  resultado=""; instalou=false; abriu=false; njan=0; erro=""; t_inst=0; t_abrir=0; exe_aberto=""

  if ! $baixado; then
    resultado="nao_baixado"; erro="arquivo ausente no cache (download oficial falhou ou foi recusado)"
  else
    # 1. o Wine sobe? (falha aqui e problema do ambiente, nao do aplicativo)
    if ! timeout "$TEMPO_BOOT" wineboot -i >>"$log" 2>&1 || ! timeout 60 wine cmd /c ver >>"$log" 2>&1; then
      resultado="inconclusivo_ambiente"; erro="Wine nao inicia neste ambiente: $(grep -m1 -iE 'assert|abort|fatal|err:' "$log" | cut -c1-200)"
    else
      # 2. instalacao silenciosa
      case "$tipo" in
        exe) cmd=(wine "$f" $args) ;;
        msi) cmd=(wine msiexec /i "$f" /qn) ;;
        zip) mkdir -p "$WORK/zip-$id"; unzip -oq "$f" -d "$WORK/zip-$id"
             inst=$(find "$WORK/zip-$id" -iname '*.exe' | head -1); cmd=(wine "$inst" $args) ;;
      esac
      antes="$WORK/$id.antes"; depois="$WORK/$id.depois"
      find "$WINEPREFIX/drive_c" -iname '*.exe' 2>/dev/null | sort > "$antes"
      t0=$(agora); timeout "$TEMPO_INSTALAR" "${cmd[@]}" >>"$log" 2>&1; rc=$?; t_inst=$(( $(agora)-t0 ))
      wineserver -w 2>/dev/null
      find "$WINEPREFIX/drive_c" -iname '*.exe' 2>/dev/null | sort > "$depois"
      novos=$(comm -13 "$antes" "$depois" | grep -viE 'unins|uninstall|setup|vc_redist|dotnet|jre|java\.exe|javaw?\.exe|javaws' || true)
      [ -n "$novos" ] && instalou=true
      [ $rc -eq 124 ] && erro="instalacao excedeu ${TEMPO_INSTALAR}s (pode pedir interacao)"
      if ! $instalou; then
        resultado="nao_instala"; [ -z "$erro" ] && erro="rc=$rc; nenhum executavel novo; $(grep -m1 -iE 'err:|fixme:|fail' "$log" | cut -c1-200)"
      else
        # 3. abrir: tenta cada executavel novo ate achar janela
        resultado="instala_nao_abre"
        while IFS= read -r exe; do
          [ -z "$exe" ] && continue
          t0=$(agora); (cd "$(dirname "$exe")" && wine "$exe" >>"$log" 2>&1 &) ; 
          for _ in $(seq 1 "$ESPERA_ABRIR"); do
            sleep 1
            njan=$(xdotool search --onlyvisible --name '.' 2>/dev/null | wc -l)
            [ "$njan" -gt 0 ] && break
          done
          sleep 3; njan=$(xdotool search --onlyvisible --name '.' 2>/dev/null | wc -l)
          if [ "$njan" -gt 0 ]; then abriu=true; t_abrir=$(( $(agora)-t0 )); exe_aberto=${exe#"$WINEPREFIX/drive_c/"}
            # so a contagem e os titulos de janela (sem captura de tela, sem dados pessoais)
            titulos=$(xdotool search --onlyvisible --name '.' 2>/dev/null | head -5 | xargs -r -n1 xdotool getwindowname | tr '\n' '|')
            resultado="funciona"; break; fi
          wineserver -k 2>/dev/null; sleep 1
        done <<< "$novos"
        $abriu || erro="${erro:+$erro; }nenhuma janela visivel em ${ESPERA_ABRIR}s; $(grep -m1 -E 'err:' "$log" | cut -c1-200)"
      fi
    fi
  fi
  wineserver -k 2>/dev/null

  # degrau sugerido (conservador: o mais baixo que resolve)
  if [ "$nativo_url" != "-" ]; then deg="nativo"; mot="existe versao Linux oficial"
  elif [ "$web_nota" != "nao" ]; then deg="web"; mot="existe alternativa web oficial"
  elif [ "$resultado" = "funciona" ]; then deg="wine"; mot="abriu janela no Wine; falta roteiro de tarefa real"
  elif [ "$resultado" = "inconclusivo_ambiente" ] || [ "$resultado" = "nao_baixado" ]; then deg="indeterminado"; mot="nao medido nesta rodada"
  else deg="convivencia"; mot="Wine falhou e nao ha degrau inferior"; fi
  alt=""; [ "$resultado" = "funciona" ] && [ "$deg" != "wine" ] && alt="wine"

  jq -cn --arg app "$id" --arg nome "$nome" --arg versao "$versao" --arg forn "$forn" --arg url "$url" \
    --arg arq "$arquivo" --arg sha "$sha" --argjson baixado "$baixado" --arg wine "$WINEV" --arg plat "$PLATAFORMA" \
    --arg res "$resultado" --argjson inst "$instalou" --argjson abriu "$abriu" --argjson njan "$njan" \
    --arg erro "$erro" --argjson ti "$t_inst" --argjson ta "$t_abrir" --arg exe "$exe_aberto" \
    --arg nurl "$nativo_url" --arg nnota "$nativo_nota" --arg wnota "$web_nota" --arg deg "$deg" --arg mot "$mot" \
    --arg alt "$alt" --argjson rodada "$RODADA" --arg data "$(date -u +%FT%TZ)" '
    {rodada:$rodada, data:$data, app:$app, nome:$nome, versao:$versao, fornecedor:$forn,
     fonte_url:$url, arquivo:$arq, baixado:$baixado, sha256:(if $sha=="" then null else $sha end),
     sha256_publicado:null, wine_versao:$wine, plataforma:$plat,
     resultado:$res, instalou:$inst, abriu_janela:$abriu, janelas_visiveis:$njan,
     executavel_aberto:(if $exe=="" then null else $exe end), erro:(if $erro=="" then null else $erro end),
     tempo_instalacao_s:$ti, tempo_abertura_s:$ta,
     nativo:{existe:($nurl!="-"), url:(if $nurl=="-" then null else $nurl end), nota:$nnota},
     web:{existe:($wnota!="nao"), nota:(if $wnota=="nao" then null else $wnota end)},
     degrau_sugerido:$deg, degraus_alternativos:(if $alt=="" then [] else [$alt] end), motivo:$mot,
     exige_licenca_windows:false}' >> "$SAIDA"
  echo "[$id] $resultado (instalou=$instalou abriu=$abriu)"
done < "$APPS_TSV"
