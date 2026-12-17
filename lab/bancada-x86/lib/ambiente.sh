# lib/ambiente.sh: detecta o ambiente da bancada. Para ser lido com "." por preparar.sh e pelos modulos.
# Preenche variaveis AMB_*. Nao altera nada na maquina e nao coleta nome, serial, MAC nem hostname.
# Variaveis so para teste: BETA_CPUINFO, BETA_MEMINFO, BETA_OSRELEASE, BETA_SEM_LDSO=1.
# Compativel com sh/bash (sem arrays).

amb__tem() { command -v "$1" >/dev/null 2>&1; }

amb__flags_todas() { # todas as flags precisam existir em $AMB__FLAGS
  for _f in "$@"; do case " $AMB__FLAGS " in *" $_f "*) ;; *) return 1 ;; esac; done
  return 0
}

amb_detectar() {
  AMB_ARQ=$(uname -m 2>/dev/null || echo desconhecida)
  AMB_KERNEL=$(uname -r 2>/dev/null || echo desconhecido)
  _cpuinfo=${BETA_CPUINFO:-/proc/cpuinfo}
  AMB_CPU_MODELO=$(awk -F': *' '/^model name/ {print $2; exit}' "$_cpuinfo" 2>/dev/null)
  [ -n "$AMB_CPU_MODELO" ] || AMB_CPU_MODELO=$(awk -F': *' '/^(Model|Hardware|Processor)/ {print $2; exit}' "$_cpuinfo" 2>/dev/null)
  [ -n "$AMB_CPU_MODELO" ] || AMB_CPU_MODELO=desconhecido
  AMB_CPU_NUCLEOS=$(grep -c '^processor' "$_cpuinfo" 2>/dev/null || echo 0)
  AMB__FLAGS=$(awk -F': *' '/^flags/ {print $2; exit}' "$_cpuinfo" 2>/dev/null)

  # Nivel x86-64 pela definicao do psABI (mesma lista do glibc e de ferramentas/inventario/coletar.sh).
  AMB_X86_NIVEL=0
  if [ "$AMB_ARQ" = x86_64 ] || amb__flags_todas lm; then
    if amb__flags_todas fpu cx8 cmov mmx fxsr sse sse2 syscall; then
      AMB_X86_NIVEL=1
      if amb__flags_todas cx16 lahf_lm popcnt pni ssse3 sse4_1 sse4_2; then
        AMB_X86_NIVEL=2
        if amb__flags_todas avx avx2 bmi1 bmi2 f16c fma abm movbe xsave; then
          AMB_X86_NIVEL=3
          amb__flags_todas avx512f avx512bw avx512cd avx512dq avx512vl && AMB_X86_NIVEL=4
        fi
      fi
    fi
  fi
  # ld.so (glibc 2.33 ou mais) e a fonte que o sistema usa; so avisa se divergir das flags.
  AMB_X86_NIVEL_LDSO=""
  if [ "$AMB_X86_NIVEL" -gt 0 ] && [ -z "${BETA_SEM_LDSO:-}" ]; then
    for _ld in /lib64/ld-linux-x86-64.so.2 /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2; do
      [ -x "$_ld" ] || continue
      _t=$("$_ld" --help 2>/dev/null | grep -o 'x86-64-v[234] (supported' | tail -1)
      case "$_t" in *v4*) AMB_X86_NIVEL_LDSO=4 ;; *v3*) AMB_X86_NIVEL_LDSO=3 ;; *v2*) AMB_X86_NIVEL_LDSO=2 ;; esac
      break
    done
  fi

  _mem=${BETA_MEMINFO:-/proc/meminfo}
  _kb=$(awk '/^MemTotal:/ {print $2; exit}' "$_mem" 2>/dev/null)
  AMB_RAM_MB=$(( ${_kb:-0} / 1024 ))

  # Disco livre onde a bancada grava (diretorio do repositorio ou do cwd).
  _kbd=$(df -Pk "${BANCADA_DIR:-.}" 2>/dev/null | awk 'NR==2 {print $4}')
  AMB_DISCO_LIVRE_GB=$(( ${_kbd:-0} / 1048576 ))

  # Virtualizacao: onde ESTAMOS (guest) e se SERVE de hospedeiro (KVM).
  AMB_VIRT=none
  if amb__tem systemd-detect-virt; then AMB_VIRT=$(systemd-detect-virt 2>/dev/null || true); [ -n "$AMB_VIRT" ] || AMB_VIRT=none; fi
  if [ "$AMB_VIRT" = none ] && case " $AMB__FLAGS " in *" hypervisor "*) true ;; *) false ;; esac; then AMB_VIRT=hipervisor-desconhecido; fi
  [ -f /.dockerenv ] && AMB_VIRT=docker
  [ -f /run/.containerenv ] && AMB_VIRT=podman
  AMB_WSL=0; grep -qi microsoft /proc/version 2>/dev/null && AMB_WSL=1
  AMB_HYPERV=0; case "$AMB_VIRT" in microsoft) AMB_HYPERV=1 ;; esac; [ "$AMB_WSL" = 1 ] && AMB_HYPERV=1
  AMB_VT=nenhuma
  case " $AMB__FLAGS " in *" vmx "*) AMB_VT=vmx ;; *" svm "*) AMB_VT=svm ;; esac
  AMB_KVM=0; [ -c /dev/kvm ] && [ -r /dev/kvm ] && [ -w /dev/kvm ] && AMB_KVM=1
  AMB_KVM_EXISTE=0; [ -c /dev/kvm ] && AMB_KVM_EXISTE=1
  AMB_CONTEINER=0; case "$AMB_VIRT" in docker|podman|lxc|lxc-libvirt|systemd-nspawn|wsl|openvz) AMB_CONTEINER=1 ;; esac

  # Motor de contêiner usavel pelo usuario atual.
  AMB_DOCKER=0; AMB_PODMAN=0
  if [ -n "${BETA_AMB_RAPIDO:-}" ]; then :
  elif amb__tem docker && timeout 8 docker info >/dev/null 2>&1; then AMB_DOCKER=1; fi
  if [ -z "${BETA_AMB_RAPIDO:-}" ] && amb__tem podman && timeout 8 podman info >/dev/null 2>&1; then AMB_PODMAN=1; fi
  if [ $AMB_DOCKER = 1 ] && [ $AMB_PODMAN = 1 ]; then AMB_MOTOR=ambos
  elif [ $AMB_DOCKER = 1 ]; then AMB_MOTOR=docker
  elif [ $AMB_PODMAN = 1 ]; then AMB_MOTOR=podman
  else AMB_MOTOR=nenhum; fi

  # Distribuicao
  _os=${BETA_OSRELEASE:-/etc/os-release}
  AMB_DISTRO_ID=$( (. "$_os" 2>/dev/null; echo "${ID:-desconhecida}") )
  AMB_DISTRO_VER=$( (. "$_os" 2>/dev/null; echo "${VERSION_ID:-}") )
  AMB_DISTRO_LIKE=$( (. "$_os" 2>/dev/null; echo "${ID_LIKE:-}") )
  AMB_DISTRO="$AMB_DISTRO_ID${AMB_DISTRO_VER:+ $AMB_DISTRO_VER}"
  AMB_FAMILIA=desconhecida
  case " $AMB_DISTRO_ID $AMB_DISTRO_LIKE " in
    *" debian "*|*" ubuntu "*) AMB_FAMILIA=debian ;;
    *" fedora "*|*" rhel "*|*" centos "*) AMB_FAMILIA=fedora ;;
    *" arch "*) AMB_FAMILIA=arch ;;
    *" suse "*|*" opensuse "*) AMB_FAMILIA=suse ;;
  esac

  # UEFI, Secure Boot, TPM
  AMB_UEFI=0; [ -d /sys/firmware/efi ] && AMB_UEFI=1
  AMB_SECUREBOOT=desconhecido
  if [ $AMB_UEFI = 0 ]; then AMB_SECUREBOOT=indisponivel
  else
    _sb=$(ls /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | head -1)
    if [ -n "$_sb" ] && [ -r "$_sb" ]; then
      case "$(od -An -t u1 -j4 -N1 "$_sb" 2>/dev/null | tr -d ' ')" in 1) AMB_SECUREBOOT=ativado ;; 0) AMB_SECUREBOOT=desativado ;; esac
    elif amb__tem mokutil; then
      case "$(mokutil --sb-state 2>&1)" in *enabled*) AMB_SECUREBOOT=ativado ;; *disabled*) AMB_SECUREBOOT=desativado ;; esac
    fi
  fi
  AMB_TPM=ausente
  if [ -d /sys/class/tpm/tpm0 ]; then
    case "$(cat /sys/class/tpm/tpm0/tpm_version_major 2>/dev/null)" in 2) AMB_TPM=2.0 ;; 1) AMB_TPM=1.2 ;; *) AMB_TPM=2.0 ;; esac
  fi

  AMB_ROOT=0; [ "$(id -u)" = 0 ] && AMB_ROOT=1
  AMB_SUDO=0; amb__tem sudo && AMB_SUDO=1
  AMB_SYSTEMD=0; [ -d /run/systemd/system ] && AMB_SYSTEMD=1
  AMB_SESSAO_GRAFICA=0; [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ] && AMB_SESSAO_GRAFICA=1
  AMB_X86=0; [ "$AMB_ARQ" = x86_64 ] && AMB_X86=1
  AMB_REDE=0
  if [ -z "${BETA_AMB_RAPIDO:-}" ] && amb__tem getent && timeout 4 getent hosts deb.debian.org >/dev/null 2>&1; then AMB_REDE=1; fi
}

# Resposta a um "token" de requisito (ver cabecalho "bancada-requer" dos modulos). Sai 0 se atendido.
amb_atende() {
  # So para testar a logica dos modulos num conteiner: BETA_BANCADA_IGNORAR="nao-conteiner systemd" trata o token como atendido.
  case " ${BETA_BANCADA_IGNORAR:-} " in *" $1 "*) return 0 ;; esac
  case "$1" in
    x86_64) [ "$AMB_X86" = 1 ] ;;
    v2) [ "$AMB_X86_NIVEL" -ge 2 ] ;;
    v3) [ "$AMB_X86_NIVEL" -ge 3 ] ;;
    root) [ "$AMB_ROOT" = 1 ] ;;
    kvm) [ "$AMB_KVM" = 1 ] ;;
    motor) [ "$AMB_MOTOR" != nenhum ] ;;
    systemd) [ "$AMB_SYSTEMD" = 1 ] ;;
    rede) [ "$AMB_REDE" = 1 ] ;;
    ram4g) [ "$AMB_RAM_MB" -ge 3800 ] ;;
    ram8g) [ "$AMB_RAM_MB" -ge 7600 ] ;;
    disco20g) [ "$AMB_DISCO_LIVRE_GB" -ge 20 ] ;;
    disco10g) [ "$AMB_DISCO_LIVRE_GB" -ge 10 ] ;;
    nao-conteiner) [ "$AMB_CONTEINER" = 0 ] ;;
    *) return 1 ;;
  esac
}

# O que fazer quando o token falha (texto para o relatorio do preparar.sh).
amb_ajuda_token() {
  case "$1" in
    x86_64) echo "precisa de CPU x86-64 (esta e $AMB_ARQ)" ;;
    v2) echo "precisa de CPU x86-64-v2 ou superior (detectado: v$AMB_X86_NIVEL)" ;;
    v3) echo "precisa de CPU x86-64-v3 ou superior (detectado: v$AMB_X86_NIVEL)" ;;
    root) echo "rode com sudo (ou como root)" ;;
    kvm) echo "precisa de /dev/kvm gravavel (ative VT-x/AMD-V na BIOS; inclua o usuario no grupo kvm; em VM, ative virtualizacao aninhada)" ;;
    motor) echo "instale Docker ou Podman e deixe o usuario usa-lo sem sudo (Debian: apt install podman)" ;;
    systemd) echo "precisa de systemd como init (nao serve em contêiner comum)" ;;
    rede) echo "precisa de acesso a internet" ;;
    ram4g) echo "precisa de pelo menos 4 GB de RAM (detectado: ${AMB_RAM_MB} MB)" ;;
    ram8g) echo "precisa de pelo menos 8 GB de RAM (detectado: ${AMB_RAM_MB} MB)" ;;
    disco20g) echo "precisa de 20 GB livres (detectado: ${AMB_DISCO_LIVRE_GB} GB)" ;;
    disco10g) echo "precisa de 10 GB livres (detectado: ${AMB_DISCO_LIVRE_GB} GB)" ;;
    nao-conteiner) echo "nao pode rodar dentro de contêiner" ;;
    *) echo "requisito desconhecido: $1" ;;
  esac
}

amb_nivel_texto() { if [ "$AMB_X86_NIVEL" -gt 0 ]; then echo "x86-64-v$AMB_X86_NIVEL"; else echo "nao-x86-64"; fi; }
