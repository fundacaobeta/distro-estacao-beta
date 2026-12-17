#!/usr/bin/env bash
# bancada-titulo: Detecta o ambiente e diz quais modulos de teste sao possiveis aqui
# Uso: lab/bancada-x86/preparar.sh [--quieto] [--nova-execucao]
#   --nova-execucao   comeca uma pasta de resultados nova (padrao: reaproveita a execucao atual)
# Nao instala nada, nao altera nada fora de lab/bancada-x86/saida/. Sai sempre com 0 (e informativo).
# Para cada modulo em modulos/NN-nome.sh le o cabecalho "# bancada-*" e confere requisitos e comandos.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
QUIETO=0
for a in "$@"; do case "$a" in
  --quieto) QUIETO=1 ;;
  --nova-execucao) BANCADA_NOVA=1; export BANCADA_NOVA ;;
  -h|--help) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "opcao desconhecida: $a" >&2; exit 2 ;;
esac; done
. "$AQUI/lib/bancada.sh"

amb_detectar
b_execucao
BANCADA_SAIDA=${BANCADA_SAIDA:-${BANCADA_SAIDA_BASE:-$BANCADA_DIR/saida}/$BANCADA_EXECUCAO}
mkdir -p "$BANCADA_SAIDA"
B_MOD=preparar; B_ARQ=$BANCADA_SAIDA/preparar.jsonl; : > "$B_ARQ"
B_N_OK=0; B_N_FALHA=0; B_N_PULADO=0; B_N_INFO=0; B_N_HUMANO=0
b_emite "$(b__linha_base ambiente),\"ambiente\":$(b_ambiente_json)}"

TXT=$BANCADA_SAIDA/preparar.txt
{
sim_nao() { [ "$1" = 1 ] && echo sim || echo nao; }
echo "Bancada x86 da Estacao Beta: preparacao (execucao $BANCADA_EXECUCAO)"
echo
echo "AMBIENTE"
echo "  CPU                : $AMB_CPU_MODELO ($AMB_CPU_NUCLEOS nucleos logicos, $AMB_ARQ)"
echo "  Nivel x86-64       : $(amb_nivel_texto) (pelas flags${AMB_X86_NIVEL_LDSO:+; ld.so diz v$AMB_X86_NIVEL_LDSO})"
[ -n "$AMB_X86_NIVEL_LDSO" ] && [ "$AMB_X86_NIVEL_LDSO" != "$AMB_X86_NIVEL" ] && echo "  AVISO              : flags e ld.so divergem (VM, emulacao ou kernel antigo); vale o menor"
echo "  RAM                : $AMB_RAM_MB MB     Disco livre aqui: $AMB_DISCO_LIVRE_GB GB"
echo "  Virtualizacao      : esta maquina e '$AMB_VIRT'; extensoes da CPU: $AMB_VT"
echo "  KVM utilizavel     : $(sim_nao $AMB_KVM) (/dev/kvm existe: $(sim_nao $AMB_KVM_EXISTE))     Hyper-V/WSL: $(sim_nao $AMB_HYPERV)"
echo "  Docker / Podman    : docker=$(sim_nao $AMB_DOCKER) podman=$(sim_nao $AMB_PODMAN)"
echo "  Distribuicao       : $AMB_DISTRO (familia $AMB_FAMILIA)     systemd: $(sim_nao $AMB_SYSTEMD)"
echo "  UEFI / Secure Boot : uefi=$(sim_nao $AMB_UEFI) secure_boot=$AMB_SECUREBOOT     TPM: $AMB_TPM"
echo "  Root / sudo        : root=$(sim_nao $AMB_ROOT) sudo=$(sim_nao $AMB_SUDO)     Sessao grafica: $(sim_nao $AMB_SESSAO_GRAFICA)"
echo "  Internet           : $(sim_nao $AMB_REDE)"
[ "$AMB_CONTEINER" = 1 ] && echo "  AVISO              : voce esta DENTRO de um conteiner; quase todos os modulos exigem maquina ou VM de verdade."
echo
echo "MODULOS"

fixavel() { # token: pode ser resolvido instalando ou mudando como roda?
  case "$1" in root|motor) return 0 ;; kvm) [ "$AMB_KVM_EXISTE" = 1 ] ;; *) return 1 ;; esac
}

for m in "$AQUI"/modulos/[0-9][0-9]-*.sh; do
  [ -e "$m" ] || continue
  nome=$(basename "$m" .sh)
  titulo=$(b_cab "$m" titulo); tempo=$(b_cab "$m" tempo); risco=$(b_cab "$m" risco)
  indisp=""; ajuste=""; faltam=""
  for t in $(b_cab "$m" requer); do
    amb_atende "$t" && continue
    if fixavel "$t"; then ajuste="$ajuste${ajuste:+; }$(amb_ajuda_token "$t")"
    else indisp="$indisp${indisp:+; }$(amb_ajuda_token "$t")"; fi
  done
  for c in $(b_cab "$m" comandos); do command -v "$c" >/dev/null 2>&1 || faltam="$faltam $c"; done
  if [ -n "$indisp" ]; then estado="INDISPONIVEL AQUI"; res=pulado
  elif [ -n "$ajuste" ] || [ -n "$faltam" ]; then estado="POSSIVEL APOS AJUSTE"; res=info
  else estado="POSSIVEL"; res=ok; fi
  printf '  %-24s [%s]\n' "$nome" "$estado"
  printf '      %s\n      tempo estimado: %s | risco: %s\n' "$titulo" "$tempo" "$risco"
  [ -n "$indisp" ] && echo "      nao da para rodar aqui: $indisp"
  [ -n "$ajuste" ] && echo "      ajuste: $ajuste"
  if [ -n "$faltam" ]; then
    echo "      faltam comandos:$faltam"
    pk=""
    case "$AMB_FAMILIA" in debian) pk=$(b_cab "$m" pacotes-debian); inst="sudo apt install $pk" ;; fedora) pk=$(b_cab "$m" pacotes-fedora); inst="sudo dnf install $pk" ;; *) inst="" ;; esac
    if [ -n "$pk" ]; then echo "      para instalar (nada e instalado por este script): $inst"
    else echo "      pacotes (Debian): $(b_cab "$m" pacotes-debian) | (Fedora): $(b_cab "$m" pacotes-fedora)"; fi
  fi
  nota=$(b_cab "$m" nota); [ -n "$nota" ] && echo "      nota: $nota"
  detalhe="$indisp${ajuste:+${indisp:+; }$ajuste}${faltam:+${indisp:+; }${ajuste:+; }faltam:$faltam}"
  case $res in
    ok) b_teste "modulo-$nome" ok "Modulo $nome pode rodar aqui" ;;
    info) b_teste "modulo-$nome" info "Modulo $nome pode rodar apos ajuste" "" "$detalhe" ;;
    pulado) b_teste "modulo-$nome" pulado "Modulo $nome" "" "" "$detalhe" ;;
  esac >/dev/null
done
echo
echo "PROXIMOS PASSOS"
echo "  1. Comece pelos modulos marcados POSSIVEL e de risco 'leitura' (01, 06, 07, 09)."
echo "  2. Modulos de risco 'altera-etc' (02, 04, 08) so em VM ou maquina descartavel. Eles pedem confirmacao."
echo "  3. Leia lab/bancada-x86/README.md para a ordem recomendada e para enviar o relatorio."
echo "  Execucao: $BANCADA_EXECUCAO   Resultados: ${BANCADA_SAIDA#$BANCADA_RAIZ/}/"
} > "$TXT" 2>&1
[ "$QUIETO" = 1 ] || cat "$TXT"
exit 0
