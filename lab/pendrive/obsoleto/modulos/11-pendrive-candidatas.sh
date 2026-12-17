#!/usr/bin/env bash
# bancada-titulo: Candidatas do pendrive (Debian, Fedora bootc, Alma Atomic; Lite e Comum) como VM com KVM: boot, RAM ociosa em 2 e 4 GB, camada comum e bootc
# bancada-tempo: 8-15 min por candidata e por tamanho de RAM
# bancada-risco: pesado
# bancada-requer: x86_64 root kvm nao-conteiner
# bancada-comandos: qemu-system-x86_64 qemu-img ssh ssh-keygen python3 base64
# bancada-pacotes-debian: qemu-system-x86 qemu-utils ovmf openssh-client python3
# bancada-pacotes-fedora: qemu-kvm edk2-ovmf openssh-clients python3
# bancada-nota: usa as imagens PRONTAS da particao BETA-IMAGENS (qcow2 comprimido) e nunca as altera: cada VM grava num disco de escrita separado, apagado no fim. Nao toca nos discos internos. Este modulo complementa o 05-imagens-bootc (que constroi as imagens e testa bootc upgrade e rollback); aqui nao ha construcao nem registro.
#
# Variaveis:
#   BETA_PENDRIVE_IMAGENS=/run/beta/imagens     onde esta a particao BETA-IMAGENS montada (manifesto.json e imagens/)
#   BETA_PENDRIVE_TRABALHO=...                  onde ficam os discos de escrita (padrao: pasta .trabalho em BETA-RESULTADOS)
#   BETA_PENDRIVE_IDS=a,b                       so estas candidatas (padrao: todas do manifesto)
#   BETA_PENDRIVE_RAMS="2048 4096"              memoria do convidado em MB
#   BETA_PENDRIVE_SECUREBOOT=1                  tambem boota cada candidata com Secure Boot ativo no OVMF (chaves da Microsoft)
# O que isto NAO prova: Secure Boot e firmware da maquina real, drivers e GPU nativos, boot nativo da candidata.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../../bancada-x86/lib/bancada.sh"
. "$AQUI/../lib/candidata.sh"
b_inicio "11-pendrive-candidatas" "$0"

IMG=${BETA_PENDRIVE_IMAGENS:-/run/beta/imagens}
TRAB=${BETA_PENDRIVE_TRABALHO:-${BANCADA_SAIDA_BASE:-/run/beta/resultados/bancada}/../.trabalho}
RAMS=${BETA_PENDRIVE_RAMS:-2048 4096}
IDS=${BETA_PENDRIVE_IDS:-}
SB=${BETA_PENDRIVE_SECUREBOOT:-0}
MANIFESTO=$IMG/manifesto.json

if ! dica=$(cand_dica_kvm); then b_teste kvm pulado "KVM utilizavel" "" "" "$dica"; b_fim 0; exit 0; fi
if [ ! -f "$MANIFESTO" ]; then b_teste manifesto pulado "Manifesto das imagens" "" "" "nao achei $MANIFESTO (a particao BETA-IMAGENS nao esta montada)"; b_fim 0; exit 0; fi
mkdir -p "$TRAB" || { b_teste trabalho falha "Pasta de trabalho" "" "$TRAB"; b_fim; exit 1; }
LISTA=$(python3 "$AQUI/../lib/manifesto.py" lista "$MANIFESTO" | awk -F'\t' '$1!="live"') || { b_teste manifesto falha "Manifesto legivel" "" "erro"; b_fim; exit 1; }
[ -n "$IDS" ] || IDS=$(echo "$LISTA" | cut -f1 | paste -sd, -)

W=$(mktemp -d /run/beta-bancada-11.XXXXXX); chmod 700 "$W"
QPID=""
parar_vm() { [ -n "$QPID" ] && kill "$QPID" 2>/dev/null && sleep 2; QPID=""; }
limpa() { parar_vm; rm -rf "$W" "$TRAB"/beta-sobreposto-*.qcow2; }
trap limpa EXIT INT TERM
ssh-keygen -q -t ed25519 -N '' -f "$W/chave" -C bancada-pendrive >/dev/null
CRED=$(base64 < "$W/chave.pub" | tr -d '\n')
PORTA=$((20000 + RANDOM % 20000))
SSHO=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -o BatchMode=yes -i "$W/chave" -p "$PORTA")
gssh() { timeout "${GTEMPO:-120}" ssh "${SSHO[@]}" root@127.0.0.1 "$@"; }
espera_ssh() { # limite_s -> imprime os segundos ate o ssh responder
  local lim=$1 t0=$SECONDS
  while [ $((SECONDS - t0)) -lt "$lim" ]; do
    GTEMPO=8 gssh true >/dev/null 2>&1 && { echo $((SECONDS - t0)); return 0; }
    kill -0 "$QPID" 2>/dev/null || return 2
    sleep 3
  done; return 1
}

sobe() { # id arquivo ram sb -> 0 se subiu o processo
  local id=$1 arq=$2 ram=$3 sb=$4 cod vars sobre args
  cod=$(cand_ovmf codigo "$sb") || { b_teste "$id.ovmf" pulado "OVMF para $id" "" "" "pacote ovmf ausente"; return 10; }
  vars=$(cand_ovmf vars "$sb") || return 10
  cp "$vars" "$W/vars.fd"
  sobre=$TRAB/beta-sobreposto-$id-$ram.qcow2
  rm -f "$sobre"
  qemu-img create -q -f qcow2 -F qcow2 -b "$IMG/imagens/$arq" "$sobre" || return 11
  mapfile -t args < <(cand_qemu_args "$sobre" "$ram" "$sb" "$PORTA" "$W/serial-$id.txt" "$cod" "$W/vars.fd" "$CRED")
  qemu-system-x86_64 "${args[@]}" -pidfile "$W/qemu.pid" >"$W/qemu.log" 2>&1 || return 12
  QPID=$(cat "$W/qemu.pid" 2>/dev/null)
}

for ID in $(echo "$IDS" | tr ',' ' '); do
  linha=$(echo "$LISTA" | awk -F'\t' -v id="$ID" '$1==id')
  if [ -z "$linha" ]; then b_teste "$ID.manifesto" falha "Candidata $ID existe no manifesto" "presente" "ausente"; continue; fi
  ARQ=$(echo "$linha" | cut -f4); BASE=$(echo "$linha" | cut -f2)
  echo "######## candidata $ID"
  if [ ! -f "$IMG/imagens/$ARQ" ]; then b_teste "$ID.arquivo" pulado "Imagem $ID gravada no pendrive" "" "" "este pendrive nao tem $ARQ (perfil menor)"; continue; fi
  [ "$BASE" = alma-atomic ] && [ "$AMB_X86_NIVEL" -lt 2 ] && { b_teste "$ID.cpu" pulado "Candidata $ID nesta CPU" "" "" "a Alma pede x86-64-v2 e a CPU e v$AMB_X86_NIVEL"; continue; }
  for RAM in $RAMS; do
    P="$ID.$RAM"
    sobe "$ID" "$ARQ" "$RAM" 0 || { b_teste "$P.sobe" falha "[$ID/$RAM MB] a VM inicia" "iniciada" "erro $?: $(head -c 200 "$W/qemu.log" 2>/dev/null)"; continue; }
    if t=$(espera_ssh 420); then
      b_teste "$P.boot" ok "[$ID/$RAM MB] boot ate o SSH com KVM" "<= 420 s" "${t} s"
      b_medida "tempo-boot-ssh" "$t" s "candidata=$ID;ram_mb=$RAM"
      sleep 60
      uso=$(gssh "awk '/MemTotal/{t=\$2} /MemAvailable/{a=\$2} END{printf \"%d\", (t-a)/1024}' /proc/meminfo" 2>/dev/null)
      b_medida "ram-ociosa" "${uso:-nan}" MB "candidata=$ID;ram_mb=$RAM"
      estado=$(gssh 'systemctl is-system-running' 2>/dev/null)
      case "$estado" in running) b_teste "$P.systemd" ok "[$ID/$RAM MB] systemd em estado normal" "running" "$estado" ;;
        degraded) b_teste "$P.systemd" info "[$ID/$RAM MB] systemd degradado (veja as unidades com falha)" "running" "degraded: $(gssh 'systemctl --failed --no-legend | head -5' 2>/dev/null | tr '\n' ';')" ;;
        *) b_teste "$P.systemd" falha "[$ID/$RAM MB] systemd em estado normal" "running" "${estado:-sem resposta}" ;; esac
      if [ "$RAM" = "$(echo "$RAMS" | awk '{print $1}')" ]; then
        saida=$(gssh '/usr/libexec/beta/verificar-camada-comum' 2>&1); rc=$?
        if [ $rc -eq 0 ]; then b_teste "$ID.camada-comum" ok "[$ID] camada comum presente na imagem" "FALHA ausente" "$(echo "$saida" | grep -c '^ok')/itens ok"
        else b_teste "$ID.camada-comum" falha "[$ID] camada comum presente na imagem" "sem FALHA" "$(echo "$saida" | grep FALHA | head -3 | tr '\n' ';')"; fi
        ativo=$(gssh 'systemctl is-active fapolicyd' 2>/dev/null)
        b_confere "$ID.fapolicyd" "[$ID] fapolicyd ativo (modo permissivo) no kernel real" "active" "${ativo:-sem resposta}"
        if gssh 'command -v bootc' >/dev/null 2>&1; then
          dg=$(gssh 'bootc status --json' 2>/dev/null | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["status"]["booted"]["image"]["imageDigest"][:19])' 2>/dev/null)
          [ -n "$dg" ] && b_teste "$ID.bootc" ok "[$ID] bootc status mostra a imagem em uso" "digest" "$dg" || b_teste "$ID.bootc" falha "[$ID] bootc status mostra a imagem em uso" "digest" "sem resposta"
        else
          b_teste "$ID.bootc" info "[$ID] sem bootc (esperado no Debian, que nao e bootc nesta rodada)"
        fi
        b_teste "$ID.upgrade-rollback" pulado "[$ID] bootc upgrade e rollback" "" "" "exigem um registro local e uma segunda versao da imagem: use o modulo 05-imagens-bootc (constroi e testa); aqui so ha as imagens prontas"
      fi
      gssh 'systemctl poweroff' >/dev/null 2>&1; sleep 8
    else
      rc=$?
      b_teste "$P.boot" falha "[$ID/$RAM MB] boot ate o SSH com KVM" "<= 420 s" "sem SSH ($( [ $rc = 2 ] && echo 'a VM terminou sozinha' || echo 'tempo esgotado')); serial: $(tail -c 300 "$W/serial-$ID.txt" 2>/dev/null | tr '\n' ' ')"
    fi
    parar_vm
    rm -f "$TRAB/beta-sobreposto-$ID-$RAM.qcow2"
  done
  if [ "$SB" = 1 ]; then
    sobe "$ID" "$ARQ" 2048 1 && { if t=$(espera_ssh 420); then
        sbl=$(gssh 'od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c' 2>/dev/null | tr -d ' ')
        [ "$sbl" = 1 ] && b_teste "$ID.secureboot" ok "[$ID] boota com Secure Boot ativo no OVMF (chaves da Microsoft). Prova a cadeia assinada da candidata, nao o firmware da maquina" "1" "$sbl" || b_teste "$ID.secureboot" falha "[$ID] boota com Secure Boot ativo no OVMF" "1" "${sbl:-nao-lido}"
      else b_teste "$ID.secureboot" falha "[$ID] boota com Secure Boot ativo no OVMF" "boot" "sem SSH"; fi; parar_vm; }
  fi
done
b_fim
