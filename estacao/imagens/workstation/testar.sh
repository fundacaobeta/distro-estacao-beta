#!/bin/sh
# Teste curto da edicao Workstation. Sem Docker e sem rede por padrao.
# Roda a parte da Workstation do teste de imagens e os invariantes das politicas por perfil.
# BETA_COM_DOCKER=1 verifica tambem as imagens ja construidas ($PREFIXO/<base>-workstation:$ROTULO, ver ../testar.sh).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
sh -n "$AQUI/rootfs/usr/libexec/beta/verificar-workstation"
sh "$AQUI/../testar.sh"
python3 "$AQUI/../../politicas/testes/test_workstation.py"
echo "workstation: ok"
