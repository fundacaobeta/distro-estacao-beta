# shellcheck shell=sh
# Estacao Beta: Flatpak de usuario desabilitado. O Flatpak nao e instalado na imagem;
# se a TI o instalar, FLATPAK_USER_DIR apontado para um caminho inexistente e somente leitura
# e a regra polkit impedem instalacao por usuario comum.
export FLATPAK_USER_DIR=/nonexistent/beta-flatpak-desabilitado
