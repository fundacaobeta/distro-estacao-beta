#!/usr/bin/env bash
# bancada-titulo: Chromium real com as politicas da Beta (chrome://policy via CDP) e a extensao do BETA Agente forcada por politica
# bancada-tempo: 15-30 min
# bancada-risco: altera-etc
# bancada-requer: root nao-conteiner
# bancada-comandos: python3 openssl
# bancada-pacotes-debian: chromium python3 python3-websocket python3-jsonschema openssl fonts-liberation nodejs
# bancada-pacotes-fedora: chromium python3 python3-websocket-client python3-jsonschema openssl liberation-fonts nodejs
# bancada-nota: grava e APAGA /etc/chromium/policies (o teste do dono faz rmtree) e /etc/chromium/initial_preferences. Faz copia antes. SO EM VM OU MAQUINA DESCARTAVEL. Desfazer: modulos/08-navegador.sh --desfazer. Roda o Chromium sem sandbox (como root), so contra 127.0.0.1.
#
# Reaproveita o que o dono ja escreveu:
#   estacao/politicas/testes/test_chromium.py        (render por edicao, chrome://policy por CDP, pagina bloqueada, download, tema forcado por CRX)
#   alicerce/extensao-navegador/teste-integracao/teste.py (extensao carregada, host de mensagens nativas falso)
# e acrescenta lib/extensao_forcada.py: a extensao instalada POR POLITICA (ExtensionSettings force_installed), que o RESULTADOS.md da extensao diz nao ter sido testada.
# Uso: sudo lab/bancada-x86/modulos/08-navegador.sh [--desfazer] [--sem-extensao]       CHROMIUM_BIN=caminho (se nao for achado)
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"

achar_chromium() {
  if [ -n "${CHROMIUM_BIN:-}" ] && [ -x "$CHROMIUM_BIN" ]; then echo "$CHROMIUM_BIN"; return; fi
  for c in /usr/lib/chromium/chromium /usr/lib64/chromium-browser/chromium-browser /usr/lib/chromium-browser/chromium-browser; do [ -x "$c" ] && { echo "$c"; return; }; done
  command -v chromium || command -v chromium-browser
}

if [ "${1:-}" = --desfazer ]; then
  amb_detectar; b_execucao
  D=${BANCADA_SAIDA_BASE:-$BANCADA_DIR/saida}/$BANCADA_EXECUCAO/08-navegador/desfazer
  [ "$(id -u)" = 0 ] || { echo "rode como root (sudo)"; exit 1; }
  [ -d "$D" ] || { echo "nada a desfazer em $D (use BANCADA_EXECUCAO=<id> para outra execucao)"; exit 1; }
  echo "Sera REMOVIDO: /etc/chromium/policies, /etc/chromium/initial_preferences, /etc/chromium/master_preferences"
  [ -f "$D/backup.tar" ] && { echo "e restaurado do backup:"; tar -tf "$D/backup.tar"; } || echo "(nao havia nada em /etc/chromium antes: ficara vazio)"
  if [ "${BETA_BANCADA_CONFIRMO:-}" != SIM-DESCARTAVEL ]; then printf 'Digite DESFAZER para continuar: '; read -r r; [ "$r" = DESFAZER ] || { echo cancelado; exit 1; }; fi
  rm -rf /etc/chromium/policies; rm -f /etc/chromium/initial_preferences /etc/chromium/master_preferences
  [ -f "$D/backup.tar" ] && tar -C / -xpf "$D/backup.tar" && echo restaurado
  exit 0
fi

b_inicio "08-navegador" "$0"
SEM_EXT=0; [ "${1:-}" = --sem-extensao ] && SEM_EXT=1
POL=$(b_repo estacao/politicas); EXTD=$(b_repo alicerce/extensao-navegador)
CH=$(achar_chromium)
[ -n "$CH" ] || { b_teste chromium pulado "Chromium instalado" "" "" "nao encontrei chromium (instale o pacote; ou defina CHROMIUM_BIN)"; b_fim 0; exit 0; }
python3 -c 'import websocket' 2>/dev/null || { b_teste python-websocket pulado "python3-websocket" "" "" "instale python3-websocket (Debian) ou python3-websocket-client (Fedora)"; b_fim 0; exit 0; }
export CHROMIUM_BIN=$CH
b_teste chromium-versao info "Chromium encontrado" "" "$("$CH" --version 2>/dev/null | head -1) ($CH)"

if ! b_confirmar_descartavel "/etc/chromium/policies e /etc/chromium/initial_preferences (apagados e recriados pelos testes); abre o Chromium sem sandbox contra 127.0.0.1"; then
  b_teste confirmacao pulado "Confirmacao de maquina descartavel" "" "" "a pessoa nao confirmou (ou nao ha terminal); nada foi alterado"
  b_fim 0; exit 0
fi
DES=$B_DIR/desfazer; mkdir -p "$DES"; chmod 700 "$DES"
[ -e /etc/chromium ] && tar -C / -cpf "$DES/backup.tar" etc/chromium 2>/dev/null
echo "backup de /etc/chromium em ${DES#$BANCADA_RAIZ/}/backup.tar (se existia). Desfazer: sudo $0 --desfazer"

converte() { # arquivo-de-saida prefixo : linhas "OK msg" / "FALHA msg [det]" -> registros
  local n=0 l msg
  while IFS= read -r l; do
    case "$l" in
      OK\ *) n=$((n+1)); msg=${l#OK}; msg=${msg# }; msg=${msg# }; b_teste "$2.$(printf '%03d' $n)" ok "$msg" ;;
      FALHA\ *) n=$((n+1)); msg=${l#FALHA}; msg=${msg# }; b_teste "$2.$(printf '%03d' $n)" falha "${msg%%  \[*}" "" "$(printf '%s' "$msg" | sed -n 's/.*  \[\(.*\)\]$/\1/p')" ;;
    esac
  done < "$1"
  [ "$n" -gt 0 ] || b_teste "$2.vazio" falha "O teste $2 produziu linhas OK/FALHA" ">0 linhas" "nenhuma; veja $(basename "$1")"
}

# ---- 1. teste do dono das politicas do Chromium, no Chromium real
echo "rodando estacao/politicas/testes/test_chromium.py (varios minutos)"
POLITICAS_DIR=$POL python3 "$POL/testes/test_chromium.py" >"$B_DIR/test_chromium.txt" 2>&1
RC=$?
converte "$B_DIR/test_chromium.txt" chromium
b_teste chromium-saida info "Codigo de saida de test_chromium.py" "0" "$RC"

# ---- 2. teste de integracao da extensao (carregada por --load-extension; host de mensagens nativas falso)
if [ "$SEM_EXT" = 0 ]; then
  # As politicas que o test_chromium.py deixou (ExtensionInstallBlocklist=* etc.) impediriam carregar a extensao: comeca limpo.
  # So apaga o que o passo anterior acabou de criar; o que existia antes esta no backup.
  rm -rf /etc/chromium/policies /etc/chromium/initial_preferences
  echo "rodando alicerce/extensao-navegador/teste-integracao/teste.py"
  chmod +x "$EXTD/teste-integracao/host_falso.py" 2>/dev/null
  BETA_EXT_DIR=$EXTD BETA_TESTE_DIR=$EXTD/teste-integracao python3 "$EXTD/teste-integracao/teste.py" >"$B_DIR/teste_extensao.txt" 2>&1
  sed -n 's/^  ok   /OK    /p; s/^  FALHA /FALHA /p' "$B_DIR/teste_extensao.txt" > "$B_DIR/teste_extensao.linhas"
  converte "$B_DIR/teste_extensao.linhas" extensao

  # ---- 3. extensao FORCADA por politica
  rm -rf /etc/chromium/policies
  echo "provando a instalacao forcada da extensao por politica"
  POLITICAS_DIR=$POL BETA_EXT_DIR=$EXTD python3 "$AQUI/../lib/extensao_forcada.py" >"$B_DIR/extensao_forcada.txt" 2>&1
  converte "$B_DIR/extensao_forcada.txt" extensao-forcada
fi

b_humano 1 navegador.admin "Abra o Chromium com uma janela de verdade (como betacomum, se o modulo 02 estiver instalado), digite chrome://extensions e chrome://policy." "A extensao do BETA Agente aparece como 'Instalada pelo administrador', sem botao de remover; chrome://policy lista as politicas da Beta sem erro e sem 'Unknown policy'."
b_humano 2 navegador.gpu "Em chrome://gpu veja se a aceleracao grafica esta ativa ('Graphics Feature Status') e abra um video de 1080p." "O video roda sem engasgar e chrome://gpu nao mostra 'Software only'. Anote o modelo da GPU do relatorio (o relatorio nao leva serial)."
echo; echo "Para DESFAZER: sudo $0 --desfazer"
b_fim
