#!/usr/bin/env bash
# bancada-titulo: Candidata do pendrive rodando nativa: discos internos intocados, raiz na RAM, boot, RAM ociosa e camada comum
# bancada-tempo: 1-2 min
# bancada-risco: leitura
# bancada-requer:
# bancada-comandos: awk sed grep python3
# bancada-pacotes-debian: util-linux python3 gawk
# bancada-pacotes-fedora: util-linux python3 gawk
# bancada-nota: so faz sentido DENTRO de uma candidata do pendrive (existe /etc/beta-pendrive.id); em outro lugar registra "pulado". Nao altera nada: so le /proc, /sys e o estado do systemd. Mede o hardware real da maquina de teste (nao ha VM): tempo de boot, RAM ociosa, firmware e o estado de cada disco interno. Substitui o antigo modulo das candidatas em VM (obsoleto/).
#
# Variaveis (so para testar a logica fora do pendrive):
#   BETA_PENDRIVE_ID_ARQ=/etc/beta-pendrive.id     "<id> <base> <edicao>" gravado na construcao
#   BETA_PENDRIVE_CMDLINE=/proc/cmdline            linha de comando do kernel
#   BETA_PENDRIVE_SYS=/sys/class/block             onde listar os discos
#   BETA_PENDRIVE_RUN=/run/beta                    onde o beta-isolar guarda o disco do pendrive e o estado dos resultados
#                                                  e o beta-edicao grava a edicao e o perfil desta inicializacao
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../../bancada-x86/lib/bancada.sh"
b_inicio "11-candidata-nativa" "$0"

IDARQ=${BETA_PENDRIVE_ID_ARQ:-/etc/beta-pendrive.id}
CMD=${BETA_PENDRIVE_CMDLINE:-/proc/cmdline}
SYS=${BETA_PENDRIVE_SYS:-/sys/class/block}
RUN=${BETA_PENDRIVE_RUN:-/run/beta}

if [ ! -s "$IDARQ" ]; then
  b_teste candidata pulado "Este sistema e uma candidata do pendrive" "" "" "nao existe $IDARQ: rode este modulo dentro de uma candidata iniciada pelo pendrive (menu do GRUB)"
  b_fim 0; exit 0
fi
read -r ID BASE ED < "$IDARQ"
# Edicao desta inicializacao: a entrada Escolar do menu usa os arquivos da Lite (D33) e o beta-edicao grava "escolar".
EDICAO=$(cat "$RUN/edicao" 2>/dev/null); EDICAO=${EDICAO:-$ED}
PERFIL=$(cat "$RUN/perfil" 2>/dev/null); PERFIL=${PERFIL:--}
case "$EDICAO" in lite|comum|escolar) ;; *) EDICAO=desconhecida ;; esac
case "$PERFIL" in escola|escola-professor|escola-secretaria|-) ;; *) PERFIL=desconhecido ;; esac
echo "######## candidata $ID ($BASE, $ED; edicao desta inicializacao: $EDICAO, perfil $PERFIL)"
b_teste "$ID.edicao" info "[$ID] edicao e perfil desta inicializacao (arquivos da candidata: $ED)" "" "edicao=$EDICAO perfil=$PERFIL"
if [ "$EDICAO" = escolar ]; then
  if tr ' ' '\n' < "$CMD" | grep -qx 'beta.edicao=escolar'; then b_teste "$ID.escolar.cmdline" ok "[$ID] entrada Escolar: beta.edicao=escolar na linha de comando" "beta.edicao=escolar" "presente"
  else b_teste "$ID.escolar.cmdline" falha "[$ID] entrada Escolar: beta.edicao=escolar na linha de comando" "beta.edicao=escolar" "ausente"; fi
fi

# 1. Argumentos de kernel que impedem montar ou ativar qualquer coisa em disco interno
for a in systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target; do
  if tr ' ' '\n' < "$CMD" | grep -qx -- "$a"; then b_teste "$ID.cmdline.$a" ok "[$ID] argumento de kernel $a presente" "$a" "$a"
  else b_teste "$ID.cmdline.$a" falha "[$ID] argumento de kernel $a presente (isolamento dos discos internos)" "$a" "ausente"; fi
done

# 2. A raiz esta na RAM (overlay sobre o squashfs do pendrive), nao em disco
raiz=$(findmnt -no FSTYPE,SOURCE / 2>/dev/null | head -1)
case "$raiz" in
  overlay*|*tmpfs*|*aufs*|*rootfs*) b_teste "$ID.raiz-na-ram" ok "[$ID] a raiz fica na RAM (overlay ou tmpfs)" "overlay/tmpfs" "$raiz" ;;
  "") b_teste "$ID.raiz-na-ram" pulado "[$ID] a raiz fica na RAM" "" "" "findmnt nao respondeu" ;;
  *) b_teste "$ID.raiz-na-ram" falha "[$ID] a raiz fica na RAM (overlay ou tmpfs)" "overlay/tmpfs" "$raiz" ;;
esac

# 3. Cada disco interno: somente leitura no kernel, sem montagem, sem swap
pen=$(cat "$RUN/pendrive-disco" 2>/dev/null)
internos=""
for d in "$SYS"/*; do
  n=$(basename "$d")
  case "$n" in sd*|nvme*|vd*|mmcblk*|hd*|xvd*) ;; *) continue ;; esac
  [ -n "$pen" ] && { [ "$n" = "$pen" ] || [ -e "$SYS/$pen/$n" ]; } && continue
  internos="$internos $n"
done
if [ -z "$pen" ]; then
  b_teste "$ID.pendrive-achado" falha "[$ID] o disco do pendrive foi identificado (particao BETA-BOOT)" "disco" "nao achei $RUN/pendrive-disco"
fi
if [ -z "$internos" ]; then
  b_teste "$ID.discos-internos" info "[$ID] nenhum disco interno visivel (maquina sem disco ou so o pendrive)"
else
  for n in $internos; do
    ro=$(blockdev --getro "/dev/$n" 2>/dev/null)
    b_confere "$ID.ro.$n" "[$ID] /dev/$n (disco interno) esta somente leitura no kernel" "1" "${ro:-sem resposta}"
    if findmnt -rn -o SOURCE 2>/dev/null | grep -qx "/dev/$n"; then b_teste "$ID.montado.$n" falha "[$ID] /dev/$n nao esta montado" "nao montado" "montado"
    else b_teste "$ID.montado.$n" ok "[$ID] /dev/$n nao esta montado" "nao montado" "nao montado"; fi
  done
  swaps=$(swapon --noheadings --raw --show=NAME 2>/dev/null)
  ruim=""
  for n in $internos; do echo "$swaps" | grep -q "^/dev/$n" && ruim="$ruim $n"; done
  if [ -z "$ruim" ]; then b_teste "$ID.swap-em-disco" ok "[$ID] nenhuma troca (swap) em disco interno" "nenhuma" "nenhuma"
  else b_teste "$ID.swap-em-disco" falha "[$ID] nenhuma troca (swap) em disco interno" "nenhuma" "$ruim"; fi
fi
estado=$(cat "$RUN/resultados-estado" 2>/dev/null)
if [ "$estado" = gravavel ]; then b_teste "$ID.resultados-no-pendrive" ok "[$ID] os resultados vao para BETA-RES, no pendrive" "gravavel" "$estado"
else b_teste "$ID.resultados-no-pendrive" falha "[$ID] os resultados vao para BETA-RES, no pendrive" "gravavel" "${estado:-sem BETA-RES}"; fi

# 4. Estado do sistema
if command -v systemctl >/dev/null 2>&1 && [ "$AMB_SYSTEMD" = 1 ]; then
  est=$(systemctl is-system-running 2>/dev/null)
  case "$est" in
    running) b_teste "$ID.systemd" ok "[$ID] systemd em estado normal" "running" "$est" ;;
    degraded) b_teste "$ID.systemd" info "[$ID] systemd degradado (veja as unidades com falha)" "running" "degraded: $(systemctl --failed --no-legend 2>/dev/null | awk '{print $2}' | head -6 | tr '\n' ' ')" ;;
    *) b_teste "$ID.systemd" falha "[$ID] systemd em estado normal" "running" "${est:-sem resposta}" ;;
  esac
  ativo=$(systemctl is-active fapolicyd 2>/dev/null)
  b_confere "$ID.fapolicyd" "[$ID] fapolicyd ativo (modo permissivo) no kernel real" "active" "${ativo:-sem resposta}"
else
  b_teste "$ID.systemd" pulado "[$ID] systemd em estado normal" "" "" "sem systemd"
fi
if [ -x /usr/libexec/beta/verificar-camada-comum ]; then
  saida=$(/usr/libexec/beta/verificar-camada-comum 2>&1); rc=$?
  if [ $rc -eq 0 ]; then b_teste "$ID.camada-comum" ok "[$ID] camada comum presente" "sem FALHA" "$(echo "$saida" | grep -c '^ok') itens ok"
  else b_teste "$ID.camada-comum" falha "[$ID] camada comum presente" "sem FALHA" "$(echo "$saida" | grep FALHA | head -3 | tr '\n' ';')"; fi
else
  b_teste "$ID.camada-comum" pulado "[$ID] camada comum presente" "" "" "verificar-camada-comum ausente"
fi
if [ "$BASE" = alma-atomic ] && [ "$AMB_X86_NIVEL" -lt 2 ]; then
  b_teste "$ID.x86-64-v2" falha "[$ID] a CPU tem x86-64-v2 (a Alma 10 exige)" "v2 ou mais" "v$AMB_X86_NIVEL"
fi

# 5. Medidas do hardware real (nao ha VM aqui)
if command -v systemd-analyze >/dev/null 2>&1; then
  t=$(systemd-analyze time 2>/dev/null | sed -n 's/.*= *\([0-9.]*\)s.*/\1/p;s/.*= *\([0-9]*\)min *\([0-9.]*\)s.*/\1 \2/p' | head -1)
  case "$t" in *" "*) t=$(echo "$t" | awk '{print $1*60+$2}') ;; esac
  [ -n "$t" ] && b_medida "tempo-boot" "$t" s "candidata=$ID;edicao=$EDICAO"
fi
up=$(awk '{print int($1)}' /proc/uptime 2>/dev/null || echo 0)
[ "$up" -lt 60 ] && b_teste "$ID.ram-ociosa-cedo" info "[$ID] a RAM ociosa foi medida com ${up}s de uptime (o ideal e esperar 60 s)"
uso=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{if (t) printf "%d", (t-a)/1024}' /proc/meminfo 2>/dev/null)
tot=$(awk '/MemTotal/{printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)
[ -n "$uso" ] && b_medida "ram-ociosa" "$uso" MB "candidata=$ID;edicao=$EDICAO;ram_total_mb=${tot:-0}"
fw=$(dmesg 2>/dev/null | grep -ci 'firmware.*\(failed\|direct firmware load\)' || true)
b_medida "firmware-faltando" "${fw:-0}" itens "candidata=$ID;edicao=$EDICAO"
sb=$(od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c 2>/dev/null | tr -d ' ')
b_teste "$ID.secure-boot" info "[$ID] Secure Boot ativo neste boot (1 = ligado)" "" "${sb:-nao-lido}"

b_humano 1 "$ID.tela-e-teclado" "[$ID] Conferir a tela, o teclado e o mouse nesta maquina" "o menu aparece, o teclado digita e nao ha tela preta ou piscando"
b_humano 2 "$ID.rede-e-som" "[$ID] Com a rede de laboratorio ligada (opcao 5), conferir se o cabo recebe IP; se houver Wi-Fi, anotar o modelo e se aparece" "IP por DHCP no cabo; Wi-Fi anotado (funciona, falta firmware ou nao aparece)"
b_fim
