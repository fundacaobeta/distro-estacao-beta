#!/usr/bin/env bash
# Prova que o kernel aceita as regras de auditoria da imagem. O auditd não roda em contêiner com PID próprio (o kernel recusa),
# então este teste usa um contêiner efêmero com --pid=host na VM do Docker. Toca no kernel compartilhado da VM, por isso:
#   - só roda se a VM não tiver regra nenhuma (auditctl -l = "No rules");
#   - carrega as regras SEM o "-e 2" (não trava o kernel), conta, e devolve o estado: auditctl -D, -b 64 -f 1.
# Uso: ./varrer-auditd.sh [imagem]   Saída: resultados/auditd-<base>.txt
set -uo pipefail
aqui=$(cd "$(dirname "$0")" && pwd)
IMG=${1:-beta-servidor/debian:base}; base=$(basename "${IMG%%:*}")
mkdir -p "$aqui/resultados"
docker run --rm --privileged --pid=host --entrypoint sh "$IMG" -c '
  set -u
  [ "$(auditctl -l 2>&1)" = "No rules" ] || { echo "RECUSADO: a VM já tem regras de auditoria; não toco"; exit 3; }
  echo "estado antes: $(auditctl -s | tr "\n" " ")"
  n=$(cat /etc/audit/rules.d/*.rules | grep -v "^-e" | grep -c "^-[aw]")
  grep -hv "^-e" /etc/audit/rules.d/*.rules > /tmp/regras.rules
  echo "regras nos arquivos (sem -e 2): $n"
  auditctl -R /tmp/regras.rules >/tmp/saida 2>&1; echo "auditctl -R terminou com código $?"; grep -E "rror|nknown|annot|nvalid" /tmp/saida | head -10
  echo "regras carregadas no kernel: $(auditctl -l | wc -l)"
  auditctl -l | grep -E "docker|dokploy|identity|sshd" | head -6
  auditctl -D >/dev/null; auditctl -b 64 -f 1 >/dev/null
  echo "estado depois: $(auditctl -s | tr "\n" " ") regras: $(auditctl -l)"
' 2>&1 | tee "$aqui/resultados/auditd-$base.txt"
