#!/bin/sh
# Testes das politicas da estacao (navegador, desktop, travas).
# Padrao: so validacao estatica e render.py; sem rede e sem Docker.
# BETA_COM_DOCKER=1 roda tambem os testes em conteiner (Chromium real, polkit, USBGuard,
# fapolicyd, dconf, udev/blockdev do USB so leitura, /run/user, userns e sandbox do Chromium, sessao descartavel
# do aluno da Escolar em conteiner com systemd: imagem beta-escolar-sessao:debian13, conteiner beta-escolar-sessao, parado no fim).
# O mesmo teste de USB e /run/user roda num Fedora 42 (BETA_SEM_FEDORA=1 pula; precisa de rede para o dnf). Imagem: BETA_IMAGEM_TESTE (padrao pol-estacao-beta:debian13);
# se nao existir, e construida de testes/Dockerfile.debian13 (cerca de 1,6 GB).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
python3 "$AQUI/testes/validar_estatico.py" "$AQUI"
python3 "$AQUI/testes/validar_escolar.py" "$AQUI"
python3 "$AQUI/testes/test_criterios.py"
python3 "$AQUI/testes/test_modelo_ameacas.py"
python3 "$AQUI/testes/test_workstation.py" "$AQUI"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "testes em conteiner pulados (BETA_COM_DOCKER=1 para rodar)"; exit 0; }
IMG=${BETA_IMAGEM_TESTE:-pol-estacao-beta:debian13}
docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/testes/Dockerfile.debian13" "$AQUI/testes"
docker run --rm -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" python3 /politicas/testes/test_chromium.py
docker run --rm --privileged -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/testes/test_sistema.sh
docker run --rm --privileged -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/testes/test_armazenamento_userns.sh
# Escolar: sessao descartavel do aluno com systemd como PID 1 (logout, duas sessoes, reinicio; professor persiste).
bash "$AQUI/testes/test_sessao_descartavel.sh"
# D25: seccomp que nega CLONE_NEWUSER modela o kernel com userns fechado, sem mexer na VM do Docker.
docker run --rm --cap-add SYS_ADMIN --security-opt seccomp="$AQUI/testes/seccomp-sem-userns.json" -v "$AQUI":/politicas:ro "$IMG" bash /politicas/testes/test_userns_chromium.sh
docker run --rm --cap-add SYS_ADMIN --security-opt seccomp="$AQUI/testes/seccomp-permite.json" -e CONTROLE=1 -v "$AQUI":/politicas:ro "$IMG" bash /politicas/testes/test_userns_chromium.sh
[ "${BETA_SEM_FEDORA:-0}" = 1 ] || docker run --rm --privileged -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "${BETA_IMAGEM_FEDORA:-fedora:42}" \
  bash -c 'dnf -y -q install util-linux e2fsprogs systemd-udev shadow-utils >/dev/null 2>&1 && bash /politicas/testes/test_armazenamento_userns.sh'
