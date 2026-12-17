#!/bin/sh
# Refaz as medições e provas em contêiner (usa rede para baixar a imagem e as assinaturas oficiais).
# Uso: sh lab/antivirus/rodar-lab.sh   (de qualquer diretório). Grava em lab/antivirus/resultados/.
# Cria só beta-antivirus-lab (imagem, ~720 MB) e beta-antivirus-main (contêiner, ~700 MB) e os remove ao final.
set -eu
cd "$(dirname "$0")"
LIVRE_GB=$(df -g / 2>/dev/null | awk 'NR==2{print $4}' || df -BG / | awk 'NR==2{sub("G","",$4);print $4}')
[ "${LIVRE_GB:-0}" -ge 8 ] || { echo "menos de 8 GB livres; parei"; exit 1; }
docker build -q -t beta-antivirus-lab . >/dev/null
docker rm -f beta-antivirus-main >/dev/null 2>&1 || true
# --privileged: loop mount e fanotify. Sem rede para fora além do freshclam.
docker run -d --name beta-antivirus-main --privileged --memory 4g -v "$PWD:/work" beta-antivirus-lab sleep infinity >/dev/null
trap 'docker rm -f beta-antivirus-main >/dev/null 2>&1; docker rmi beta-antivirus-lab >/dev/null 2>&1' EXIT
docker exec beta-antivirus-main sh -c 'freshclam --stdout --quiet; cp -r /work/estacao /tmp/estacao'
for s in medir-clamav.sh medir-onaccess.sh medir-reload.sh espelho.sh provar-pendrive.sh provar-smb.sh; do
  echo "== $s"; docker exec -e OUT=/work/resultados beta-antivirus-main timeout 900 bash "/work/$s" || echo "aviso: $s saiu com erro"
done
