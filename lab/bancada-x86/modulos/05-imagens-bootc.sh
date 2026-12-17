#!/usr/bin/env bash
# bancada-titulo: Imagens bootc (Fedora, Alma): construir, gerar disco, boot em QEMU+KVM, RAM ociosa em 2 e 4 GB, bootc upgrade e rollback, Secure Boot
# bancada-tempo: 60-120 min por base na primeira vez (a maior parte e o build das imagens)
# bancada-risco: pesado
# bancada-requer: x86_64 root kvm rede disco20g ram8g nao-conteiner
# bancada-comandos: podman qemu-system-x86_64 qemu-img ssh ssh-keygen python3 curl sha256sum
# bancada-pacotes-debian: podman qemu-system-x86 qemu-utils ovmf openssh-client python3 curl
# bancada-pacotes-fedora: podman qemu-kvm edk2-ovmf openssh-clients python3 curl
# bancada-nota: usa o podman do root para construir e para o image-builder-cli (ghcr.io/osbuild/image-builder-cli; o bootc-image-builder antigo e opcional). Cria um registro local temporario (registry:2) na porta 5000. Nao altera /etc. Precisa de 20 GB livres e baixa imagens grandes. O Debian nao tem bootc nesta rodada (ver estacao/imagens/RESULTADOS.md).
#
# Uso: sudo lab/bancada-x86/modulos/05-imagens-bootc.sh [base ...]       (padrao: fedora-bootc alma-atomic)
#   BETA_BANCADA_ETAPAS="construir disco ram atualizar"   etapas a rodar (padrao: todas; "ram" inclui Secure Boot)
#   BETA_BANCADA_RAMS="2048 4096"      memoria do convidado em MB (medicao de RAM ociosa)
#   BETA_BANCADA_CPUS="host"           modelos de CPU do QEMU; acrescente "Nehalem" (v2) e "Haswell" (v3) para provar o nivel minimo
#   BETA_BANCADA_PACOTE_V2=htop        pacote que diferencia a imagem v2 da v1 (a atualizacao simulada)
#   BETA_BANCADA_CONSTRUTOR=image-builder|bib   gerador do disco (padrao: image-builder, que substitui o bootc-image-builder; "bib" usa o contêiner antigo)
#   BETA_BANCADA_IBC / BETA_BANCADA_BIB         imagens dos geradores; BETA_BANCADA_FS=xfs  sistema de arquivos da raiz
# Onde mora o que: imagens no armazenamento do podman do root (prefixo localhost/beta-bancada/); discos em saida/<exec>/05-imagens-bootc/.
# Limpeza (lista, nao apaga): ao final o modulo imprime as imagens, o contêiner do registro e os discos para a pessoa remover.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "05-imagens-bootc" "$0"

BASES=("$@"); [ ${#BASES[@]} -gt 0 ] || BASES=(fedora-bootc alma-atomic)
ETAPAS=${BETA_BANCADA_ETAPAS:-construir disco ram atualizar}
RAMS=${BETA_BANCADA_RAMS:-2048 4096}
CPUS=${BETA_BANCADA_CPUS:-host}
PACOTE_V2=${BETA_BANCADA_PACOTE_V2:-htop}
CONSTRUTOR=${BETA_BANCADA_CONSTRUTOR:-image-builder}
IBC=${BETA_BANCADA_IBC:-ghcr.io/osbuild/image-builder-cli:latest}
BIB=${BETA_BANCADA_BIB:-quay.io/centos-bootc/bootc-image-builder:latest}
FS=${BETA_BANCADA_FS:-xfs}
IMGS=$(b_repo estacao/imagens)
etapa() { case " $ETAPAS " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
nivel_min() { case "$1" in alma-atomic) echo 2 ;; *) echo 1 ;; esac; }

W=$(mktemp -d /var/tmp/beta-bancada-05.XXXXXX); chmod 700 "$W"
PORTA_SSH=$((20000 + RANDOM % 20000))
QPID=""
parar_vm() { [ -n "$QPID" ] && kill "$QPID" 2>/dev/null && sleep 2; QPID=""; }
limpa() { parar_vm; podman rm -f beta-bancada-registro >/dev/null 2>&1; rm -rf "$W"; }
trap limpa EXIT INT TERM

# ---------- ferramentas de convidado
ssh-keygen -q -t ed25519 -N '' -f "$W/chave" -C bancada-teste >/dev/null
SENHA=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
SSHO=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5 -o BatchMode=yes -i "$W/chave" -p "$PORTA_SSH")
gssh() { timeout "${GTEMPO:-120}" ssh "${SSHO[@]}" betateste@127.0.0.1 "$@"; }
gsudo() { local c; c=$(printf '%q ' "$@"); printf '%s\n' "$SENHA" | timeout "${GTEMPO:-120}" ssh "${SSHO[@]}" betateste@127.0.0.1 "sudo -S -p '' bash -c $(printf '%q' "$c")" 2>&1; }

acha_ovmf() { # codigo|vars [secboot]
  local tipo=$1 sb=${2:-0} f
  if [ "$tipo" = codigo ] && [ "$sb" = 0 ]; then set -- /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd /usr/share/edk2/x64/OVMF_CODE.4m.fd
  elif [ "$tipo" = codigo ]; then set -- /usr/share/OVMF/OVMF_CODE_4M.secboot.fd /usr/share/OVMF/OVMF_CODE.secboot.fd /usr/share/edk2/ovmf/OVMF_CODE.secboot.fd /usr/share/edk2/x64/OVMF_CODE.secboot.4m.fd
  elif [ "$sb" = 0 ]; then set -- /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd /usr/share/edk2/x64/OVMF_VARS.4m.fd
  else set -- /usr/share/OVMF/OVMF_VARS_4M.ms.fd /usr/share/OVMF/OVMF_VARS.ms.fd /usr/share/edk2/ovmf/OVMF_VARS.secboot.fd /usr/share/edk2/x64/OVMF_VARS.secboot.4m.fd; fi
  for f in "$@"; do [ -f "$f" ] && { echo "$f"; return 0; }; done; return 1
}

# inicia_vm DISCO RAM_MB CPU SECBOOT(0|1) SERIAL
inicia_vm() {
  local disco=$1 ram=$2 cpu=$3 sb=$4 serial=$5 cod vars
  cod=$(acha_ovmf codigo "$sb") || return 10
  vars=$(acha_ovmf vars "$sb") || return 10
  cp "$vars" "$W/vars.fd"
  qemu-img create -q -f qcow2 -F qcow2 -b "$disco" "$W/sobreposto.qcow2" || return 11
  qemu-system-x86_64 -machine q35,smm=on -enable-kvm -cpu "$cpu" -smp 2 -m "$ram" \
    -global driver=cfi.pflash01,property=secure,value=on \
    -drive if=pflash,format=raw,readonly=on,file="$cod" -drive if=pflash,format=raw,file="$W/vars.fd" \
    -drive file="$W/sobreposto.qcow2",if=virtio,format=qcow2 \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:$PORTA_SSH-:22 -device virtio-net-pci,netdev=n0 \
    -display none -serial "file:$serial" -daemonize -pidfile "$W/qemu.pid" >"$W/qemu.log" 2>&1 || return 12
  QPID=$(cat "$W/qemu.pid" 2>/dev/null)
}
espera_ssh() { # limite_s -> imprime segundos ate o ssh responder; falha se estourar
  local lim=$1 t0=$SECONDS
  while [ $((SECONDS - t0)) -lt "$lim" ]; do
    GTEMPO=8 gssh true >/dev/null 2>&1 && { echo $((SECONDS - t0)); return 0; }
    sleep 3
  done; return 1
}
digest_booted() { gsudo bootc status --json | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["status"]["booted"]["image"]["imageDigest"])' 2>/dev/null; }
digest_staged() { gsudo bootc status --json | python3 -c 'import json,sys; d=json.load(sys.stdin); s=d["status"].get("staged"); print(s["image"]["imageDigest"] if s else "")' 2>/dev/null; }
reinicia() { # reinicia o convidado e espera voltar; imprime segundos
  local t0=$SECONDS
  GTEMPO=20 gsudo systemctl reboot >/dev/null 2>&1; sleep 15
  espera_ssh 300 >/dev/null || return 1
  echo $((SECONDS - t0))
}

# ---------- registro local (para upgrade/rollback)
registro() {
  podman rm -f beta-bancada-registro >/dev/null 2>&1
  podman run -d --name beta-bancada-registro -p 127.0.0.1:5000:5000 docker.io/library/registry:2 >/dev/null 2>"$W/reg.err"
}

for B in "${BASES[@]}"; do
  echo "######## base $B"
  if [ ! -f "$IMGS/$B/Containerfile" ]; then b_teste "$B.base" falha "Base $B existe em estacao/imagens" "Containerfile" "ausente"; continue; fi
  MIN=$(nivel_min "$B")
  if [ "$AMB_X86_NIVEL" -lt "$MIN" ]; then
    b_teste "$B.cpu" pulado "Base $B nesta CPU" "" "" "a base pede x86-64-v$MIN e a CPU e v$AMB_X86_NIVEL"; continue
  fi
  TAG1=localhost/beta-bancada/$B:v1; TAG2=localhost/beta-bancada/$B:v2
  DIR=$B_DIR/$B; mkdir -p "$DIR"
  PLAT=${BETA_BANCADA_PLATAFORMA:-linux/amd64}; [ "$MIN" = 2 ] && [ -z "${BETA_BANCADA_PLATAFORMA:-}" ] && PLAT=linux/amd64/v2

  # ---- construir
  if etapa construir; then
    for V in v1 v2; do
      if [ "$V" = v1 ]; then PE=""; else PE=$PACOTE_V2; fi
      t0=$SECONDS
      construir_v() { PLATAFORMA=$1 MOTOR=podman PREFIXO=localhost/beta-bancada ROTULO=$V PACOTE_EXTRA=$PE SAIDA=$DIR/construir \
           bash "$IMGS/construir.sh" "$B" >"$DIR/construir-$V.log" 2>&1; }
      OKB=0; construir_v "$PLAT" && OKB=1
      if [ "$OKB" = 0 ] && [ "$PLAT" != linux/amd64 ]; then   # o podman pode nao aceitar a variante /v2: tenta amd64 simples
        b_teste "$B.plataforma-$V" info "[$B] build em $PLAT falhou; tentando linux/amd64" "" "$(tail -n 2 "$DIR/construir-$V.log" | tr '\n' ' ')"
        PLAT=linux/amd64; construir_v "$PLAT" && OKB=1
      fi
      if [ "$OKB" = 1 ]; then
        b_teste "$B.build-$V" ok "[$B] podman build da imagem $V ($PLAT)"
        b_medida "build-$V" $((SECONDS - t0)) s "base=$B;plataforma=$PLAT"
        b_medida "tamanho-$V" "$(podman image inspect "localhost/beta-bancada/$B:$V" --format '{{.Size}}' 2>/dev/null || echo 0)" bytes "base=$B"
      else
        b_teste "$B.build-$V" falha "[$B] podman build da imagem $V" "build ok" "$(tail -n 3 "$DIR/construir-$V.log" | tr '\n' ' ')"
      fi
    done
  fi
  podman image exists "$TAG1" || { b_teste "$B.imagem" pulado "[$B] imagem $TAG1 no podman do root" "" "" "nao existe (rode a etapa construir)"; continue; }

  # ---- disco (bootc-image-builder)
  DISCO=$DIR/disco/disco.qcow2
  if etapa disco; then
    mkdir -p "$DIR/disco"
    cat > "$W/config.toml" <<TOML
[[customizations.user]]
name = "betateste"
password = "$SENHA"
key = "$(cat "$W/chave.pub")"
groups = ["wheel"]
TOML
    if [ "$CONSTRUTOR" = bib ]; then
      # compatibilidade: o contêiner antigo bootc-image-builder (descontinuado em favor do image-builder)
      CMD=("$BIB" --type qcow2 --rootfs "$FS" --local "$TAG1")
      MONTA=(-v "$W/config.toml":/config.toml:ro)
    else
      CMD=("$IBC" build --blueprint /blueprint.toml --output-dir /output --bootc-ref "$TAG1" --bootc-default-fs "$FS" qcow2)
      MONTA=(-v "$W/config.toml":/blueprint.toml:ro)
    fi
    if podman run --rm --privileged --pull=missing --security-opt label=type:unconfined_t \
         -v "$DIR/disco":/output -v /var/lib/containers/storage:/var/lib/containers/storage \
         "${MONTA[@]}" "${CMD[@]}" >"$DIR/construtor.log" 2>&1; then
      Q=$(find "$DIR/disco" -name '*.qcow2' 2>/dev/null | head -1)
      [ -n "$Q" ] && mv "$Q" "$DISCO"
      [ -s "$DISCO" ] && b_teste "$B.disco" ok "[$B] $CONSTRUTOR gera o disco qcow2" || b_teste "$B.disco" falha "[$B] disco qcow2" "arquivo" "ausente"
    else
      b_teste "$B.disco" falha "[$B] $CONSTRUTOR gera o disco qcow2" "saida 0" "$(tail -n 3 "$DIR/construtor.log" | tr '\n' ' ')"
    fi
  fi
  [ -s "$DISCO" ] || { b_teste "$B.disco-existe" pulado "[$B] disco para boot" "" "" "sem disco (rode a etapa disco)"; continue; }

  # ---- boot e RAM ociosa
  if etapa ram; then
    for CPU in $CPUS; do
      for RAM in $RAMS; do
        ctx="base=$B;cpu=$CPU;ram_convidado_mb=$RAM;estado=ocioso-sem-login"
        if ! inicia_vm "$DISCO" "$RAM" "$CPU" 0 "$DIR/serial-$CPU-$RAM.log"; then
          b_teste "$B.boot.$CPU.$RAM" falha "[$B] iniciar a VM (cpu $CPU, $RAM MB)" "VM iniciada" "qemu falhou: $(head -c 200 "$W/qemu.log")"; continue
        fi
        if T=$(espera_ssh 300); then
          b_teste "$B.boot.$CPU.$RAM" ok "[$B] boot completo com $RAM MB e CPU $CPU (ssh em ${T}s)"
          b_medida "tempo-ate-ssh" "$T" s "$ctx"
          sleep 120   # estabiliza servicos de primeira inicializacao
          LIVRE=$(gssh 'awk "/^MemTotal:/{t=\$2} /^MemAvailable:/{a=\$2} END{print t, a}" /proc/meminfo')
          TOTAL=${LIVRE% *}; DISP=${LIVRE#* }
          if [ -n "$TOTAL" ] && [ "$TOTAL" != "$LIVRE" ]; then
            b_medida "ram-ociosa-usada" $(( (TOTAL - DISP) / 1024 )) MB "$ctx"
            b_medida "ram-total-visivel" $(( TOTAL / 1024 )) MB "$ctx"
            b_medida "ram-ociosa-livre" $(( DISP / 1024 )) MB "$ctx"
          else b_teste "$B.ram.$CPU.$RAM" falha "[$B] ler /proc/meminfo do convidado" "numeros" "$LIVRE"; fi
          b_teste "$B.processos.$CPU.$RAM" info "[$B] maiores consumidores (RSS) no convidado" "" "$(gssh 'ps -eo rss=,comm= --sort=-rss | head -6 | tr -s " " | tr "\n" ";"')"
          b_teste "$B.systemd.$CPU.$RAM" info "[$B] systemd-analyze" "" "$(gssh 'systemd-analyze 2>/dev/null | head -1')"
          b_teste "$B.sessao.$CPU.$RAM" info "[$B] gerenciador de login ativo" "" "$(gssh 'systemctl is-active display-manager lightdm gdm sddm 2>/dev/null | tr "\n" " "')"
          [ "$RAM" = 2048 ] && b_humano 1 "$B.lite2gb" "No convidado de 2 GB, abra pela VM (virt-viewer/qemu com -display gtk) uma sessao Xfce da edicao Lite, abra o Chromium e o editor de texto e some a RAM usada (free -m)." "Com o navegador e um app de escritorio abertos, MemAvailable do convidado de 2 GB nao chega a zero e nao ha OOM-kill (dmesg | grep -i oom vazio)."
        else
          b_teste "$B.boot.$CPU.$RAM" falha "[$B] boot completo com $RAM MB e CPU $CPU" "ssh em 300 s" "sem ssh; veja serial-$CPU-$RAM.log em saida/"
        fi
        parar_vm
      done
    done
    # Secure Boot (firmware com chaves da Microsoft)
    if acha_ovmf codigo 1 >/dev/null && acha_ovmf vars 1 >/dev/null; then
      if inicia_vm "$DISCO" 4096 host 1 "$DIR/serial-sb.log" && espera_ssh 300 >/dev/null; then
        SB=$(gssh 'od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | tr -d " "')
        [ "$SB" = 1 ] && b_teste "$B.secureboot" ok "[$B] boota com Secure Boot ATIVO (OVMF com chaves da Microsoft)" "1" "$SB" || b_teste "$B.secureboot" falha "[$B] boota com Secure Boot ativo" "SecureBoot=1" "${SB:-nao-lido}"
      else b_teste "$B.secureboot" falha "[$B] boota com Secure Boot (OVMF secboot)" "ssh em 300 s" "nao subiu (a cadeia shim/grub/kernel e assinada?)"; fi
      parar_vm
    else b_teste "$B.secureboot" pulado "[$B] Secure Boot no convidado" "" "" "faltam OVMF_CODE.secboot e OVMF_VARS.ms (pacote ovmf)"; fi
  fi

  # ---- bootc upgrade e rollback
  if etapa atualizar; then
    podman image exists "$TAG2" || { b_teste "$B.atualizar" pulado "[$B] upgrade e rollback" "" "" "imagem v2 nao existe"; continue; }
    if ! registro; then b_teste "$B.registro" falha "[$B] registro local registry:2" "rodando" "$(head -c 200 "$W/reg.err")"; continue; fi
    sleep 3
    podman push --tls-verify=false --digestfile "$W/d1" "$TAG1" "localhost:5000/beta/$B:atual" >/dev/null 2>&1
    D1=$(cat "$W/d1" 2>/dev/null)
    if inicia_vm "$DISCO" 4096 host 0 "$DIR/serial-upgrade.log" && espera_ssh 300 >/dev/null; then
      gsudo systemctl disable --now bootc-fetch-apply-updates.timer >/dev/null 2>&1   # a documentacao do bootc avisa que o timer pode desfazer o rollback
      gsudo mkdir -p /etc/containers/registries.conf.d >/dev/null
      printf '[[registry]]\nlocation = "10.0.2.2:5000"\ninsecure = true\n' | gsudo tee /etc/containers/registries.conf.d/99-bancada.conf >/dev/null
      GTEMPO=600 gsudo bootc switch --transport registry "10.0.2.2:5000/beta/$B:atual" >"$DIR/switch.log" 2>&1
      if R=$(reinicia); then
        [ "$(digest_booted)" = "$D1" ] && b_teste "$B.switch" ok "[$B] bootc switch para o registro local e reinicio na imagem v1 (reinicio em ${R}s)" || b_teste "$B.switch" falha "[$B] bootc switch e reinicio" "digest $D1" "$(digest_booted)"
      else b_teste "$B.switch" falha "[$B] a VM volta apos o bootc switch" "ssh em 300 s" "nao voltou"; parar_vm; continue; fi
      podman push --tls-verify=false --digestfile "$W/d2" "$TAG2" "localhost:5000/beta/$B:atual" >/dev/null 2>&1
      D2=$(cat "$W/d2" 2>/dev/null)
      t0=$SECONDS; GTEMPO=900 gsudo bootc upgrade >"$DIR/upgrade.log" 2>&1; TUP=$((SECONDS - t0))
      b_medida "upgrade-tempo" "$TUP" s "base=$B;pacote_extra=$PACOTE_V2"
      [ "$(digest_staged)" = "$D2" ] && b_teste "$B.upgrade-staged" ok "[$B] bootc upgrade deixa a v2 em staged" || b_teste "$B.upgrade-staged" falha "[$B] bootc upgrade deixa a v2 em staged" "digest $D2" "$(digest_staged) $(tail -n 1 "$DIR/upgrade.log")"
      if R=$(reinicia); then
        [ "$(digest_booted)" = "$D2" ] && b_teste "$B.upgrade-boot" ok "[$B] apos reiniciar, a imagem em uso e a v2 (reinicio em ${R}s)" || b_teste "$B.upgrade-boot" falha "[$B] apos reiniciar, a v2 esta em uso" "digest $D2" "$(digest_booted)"
        gsudo bash -c "rpm -q $PACOTE_V2 >/dev/null 2>&1 || dpkg -s $PACOTE_V2 >/dev/null 2>&1" && b_teste "$B.upgrade-pacote" ok "[$B] o pacote $PACOTE_V2 da v2 existe no sistema atualizado" || b_teste "$B.upgrade-pacote" falha "[$B] o pacote $PACOTE_V2 existe apos o upgrade" "instalado" "ausente"
      else b_teste "$B.upgrade-boot" falha "[$B] a VM volta apos o upgrade" "ssh em 300 s" "nao voltou"; parar_vm; continue; fi
      gsudo bootc rollback >"$DIR/rollback.log" 2>&1
      if R=$(reinicia); then
        [ "$(digest_booted)" = "$D1" ] && b_teste "$B.rollback" ok "[$B] bootc rollback volta a imagem v1 (reinicio em ${R}s)" || b_teste "$B.rollback" falha "[$B] bootc rollback volta a v1" "digest $D1" "$(digest_booted)"
      else b_teste "$B.rollback" falha "[$B] a VM volta apos o rollback" "ssh em 300 s" "nao voltou"; fi
    else b_teste "$B.atualizar" falha "[$B] VM para upgrade sobe" "ssh em 300 s" "nao subiu"; fi
    parar_vm
  fi
done

b_teste debian.bootc info "Debian 13 nao tem bootc nesta rodada" "" "medir a RAM do Debian exige instalar a edicao em VM por ISO/debootstrap (passo humano abaixo)"
b_humano 2 imagens.debian-ram "Instale o Debian 13 com a edicao Lite (estacao/instalador) numa VM de 2 GB e outra de 4 GB e meca: free -m depois de 2 min no greeter." "Os dois numeros (usado em 2 GB e em 4 GB) vao para o relatorio; em 2 GB o sistema nao entra em swap pesado nem OOM."
b_humano 3 imagens.limpeza "Quando terminar, remova o que o modulo criou (lista abaixo; o modulo NAO apaga imagens): sudo podman rmi localhost/beta-bancada/<base>:v1 ... ; discos e logs: lab/bancada-x86/saida/<execucao>/05-imagens-bootc/." "Nenhuma imagem localhost/beta-bancada/* sobra no podman do root (sudo podman images)."
echo "Imagens criadas (nao removidas):"; podman images --format '  {{.Repository}}:{{.Tag}} {{.Size}}' 2>/dev/null | grep beta-bancada
b_fim
