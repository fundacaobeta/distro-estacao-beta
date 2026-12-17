# lib/candidata.sh: funcoes puras para subir uma imagem candidata como VM com KVM a partir do pendrive.
# Para ser lido com "." (bash). Nao inicia nada por si so; os testes chamam as funcoes com arquivos falsos.

# Procura o firmware OVMF: cand_ovmf codigo|vars [secboot 0|1]
cand_ovmf() {
  local tipo=$1 sb=${2:-0} f
  if [ "$tipo" = codigo ] && [ "$sb" = 0 ]; then set -- /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd
  elif [ "$tipo" = codigo ]; then set -- /usr/share/OVMF/OVMF_CODE_4M.secboot.fd /usr/share/OVMF/OVMF_CODE.secboot.fd /usr/share/edk2/ovmf/OVMF_CODE.secboot.fd
  elif [ "$sb" = 0 ]; then set -- /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd
  else set -- /usr/share/OVMF/OVMF_VARS_4M.ms.fd /usr/share/OVMF/OVMF_VARS.ms.fd /usr/share/edk2/ovmf/OVMF_VARS.secboot.fd; fi
  for f in "$@"; do [ -f "$f" ] && { echo "$f"; return 0; }; done
  return 1
}

# Imprime, um por linha, os argumentos do qemu-system-x86_64.
# cand_qemu_args SOBREPOSTO RAM_MB SECBOOT PORTA_SSH SERIAL CODIGO VARS CREDENCIAL_B64 [CPU]
# O disco da candidata e um qcow2 de escrita (sobreposto) apoiado na imagem do pendrive: a imagem nunca e alterada.
cand_qemu_args() {
  local sobre=$1 ram=$2 sb=$3 porta=$4 serial=$5 cod=$6 vars=$7 cred=$8 cpu=${9:-host}
  printf '%s\n' -machine q35,smm=on -enable-kvm -cpu "$cpu" -smp 2 -m "$ram" -nodefaults -no-user-config
  [ "$sb" = 1 ] && printf '%s\n' -global driver=cfi.pflash01,property=secure,value=on
  printf '%s\n' -drive "if=pflash,format=raw,readonly=on,file=$cod" -drive "if=pflash,format=raw,file=$vars"
  printf '%s\n' -drive "file=$sobre,if=virtio,format=qcow2,cache=unsafe,discard=unmap"
  printf '%s\n' -netdev "user,id=n0,restrict=off,hostfwd=tcp:127.0.0.1:$porta-:22" -device virtio-net-pci,netdev=n0
  printf '%s\n' -device virtio-rng-pci -vga none -device virtio-gpu-pci -display none
  printf '%s\n' -serial "file:$serial"
  # Credencial do systemd: instala a chave publica efemera em /root/.ssh/authorized_keys (systemd 254 ou mais novo).
  printf '%s\n' -smbios "type=11,value=io.systemd.credential.binary:ssh.authorized_keys.root=$cred"
  printf '%s\n' -daemonize
}

# Confere se o KVM esta utilizavel e devolve uma dica em portugues se nao estiver.
cand_dica_kvm() {
  if [ -w /dev/kvm ]; then return 0; fi
  if [ ! -e /dev/kvm ]; then
    echo "O KVM nao esta disponivel: ligue a virtualizacao (Intel VT-x ou AMD-V / SVM) na BIOS ou UEFI e reinicie o pendrive. Sem ela as candidatas sao puladas."
  else
    echo "/dev/kvm existe, mas este usuario nao pode usa-lo: rode como root (o menu ja faz isso)."
  fi
  return 1
}
