#!/bin/sh
# Teste estatico de instalar-debian/: sem rede, sem Docker, sem root, sem alterar o sistema.
#   - sintaxe dos scripts; --help e argumento invalido sem precisar de root;
#   - referencias do script existem (instalar.sh, rootfs da camada comum, verificador);
#   - pacotes do Containerfile da base Debian estao na lista do script;
#   - o script nunca chama ferramenta de disco (particao, formatacao, boot);
#   - as travas que podem prender a pessoa passam por confirmar(), e ha --desfazer e registro.
# A prova em VM (QEMU) esta em ESTUDO.md; nao roda aqui.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
S="$AQUI/aplicar-beta.sh"
falha() { echo "FALHA: $*" >&2; exit 1; }

bash -n "$S" || falha "sintaxe aplicar-beta.sh"
sh -n "$AQUI/verificar-instalado.sh" || falha "sintaxe verificar-instalado.sh"
sh -n "$0"
sh -n "$AQUI/vm/estado.sh" || falha "sintaxe vm/estado.sh"
sh -n "$AQUI/vm/provas.sh" || falha "sintaxe vm/provas.sh"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -S warning "$AQUI"/*.sh "$AQUI"/vm/*.sh || falha "shellcheck instalar-debian"
fi

# Uso sem root.
bash "$S" --help >/dev/null || falha "--help"
saida=$(bash "$S" --opcao-que-nao-existe 2>&1) && falha "argumento invalido deveria falhar"
echo "$saida" | grep -q 'argumento desconhecido' || falha "mensagem de argumento invalido"
if [ "$(id -u)" != 0 ]; then
  saida=$(bash "$S" --edicao lite 2>&1) && falha "sem root deveria falhar"
  echo "$saida" | grep -q 'rode como root' || falha "mensagem de root"
fi

# Referencias.
for f in estacao/politicas/instalar.sh estacao/imagens/comum/rootfs/usr/libexec/beta/verificar-camada-comum \
         estacao/imagens/comum/rootfs/usr/libexec/beta/noexec-home estacao/imagens/debian/Containerfile; do
  [ -f "$RAIZ/$f" ] || falha "referencia ausente: $f"
done
grep -q 'estacao/imagens/comum/rootfs' "$S" || grep -q 'COMUM=' "$S" || falha "script nao usa o rootfs comum"
grep -q 'instalar.sh' "$S" || falha "script nao chama instalar.sh"
grep -q 'verificar-instalado' "$S" || falha "script nao chama o verificador"

# Pacotes da camada comum do Containerfile devem estar na lista.
for p in chromium chromium-sandbox fapolicyd usbguard sssd-dbus pcscd opensc fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation fontconfig; do
  grep -Eq "(^|[[:space:]])$p([[:space:]\\\\]|\$)" "$RAIZ/estacao/imagens/debian/Containerfile" || falha "Containerfile nao cita $p (lista de referencia mudou?)"
  grep -E '^PACOTES=' "$S" | grep -Eq "(^|[ \"])$p([ \"]|\$)" || falha "PACOTES de aplicar-beta.sh sem $p"
done

# Nada de ferramenta de disco ou de boot.
if grep -vE '^[[:space:]]*#' "$S" | grep -Eq '(^|[^[:alnum:]_-])(mkfs[.a-z0-9]*|parted|fdisk|sfdisk|sgdisk|gdisk|wipefs|mkswap|dd|grub-install|update-grub|efibootmgr|cryptsetup|lvremove|pvremove|shred)([^[:alnum:]_-]|$)'; then
  falha "aplicar-beta.sh chama ferramenta de disco ou de boot"
fi
# Exclusoes: so os caminhos do proprio registro.
if grep -vE '^[[:space:]]*#' "$S" | grep -E 'rm -r|rm -fr|find .*-delete' | grep -v 'rm -rf "\$STAGE"'; then
  falha "aplicar-beta.sh usa exclusao recursiva fora do diretorio temporario"
fi

# Travas com confirmacao e reversao.
for k in 'confirmar "Criar o usuario da TI' 'confirmar "Ligar o USBGuard' 'confirmar "Instalar os pacotes' 'confirmar "Desfazer' 'confirmar "Passar o fapolicyd' 'confirmar "Tirar'; do
  grep -Fq "$k" "$S" || falha "falta confirmacao: $k"
done
grep -q "permissive = 1" "$S" || falha "primeira rodada deve deixar o fapolicyd permissivo"
grep -q 'beta-usbguard-reverter' "$S" || falha "falta o desligamento automatico do USBGuard"
grep -q -- '--desfazer' "$S" || falha "falta --desfazer"
grep -q 'registro.log' "$S" || falha "falta registro"
grep -q 'visudo -cf' "$S" || falha "sudoers precisa ser validado antes de instalar"
# --desfazer: so tira o noexec (nao reabre suid/dev) e registra as pastas que criou.
grep -q 'remount,bind,exec "\$p"' "$S" || falha "--desfazer deve remontar so com exec"
grep -q 'registra_pastas /etc/beta/usb-escrita.d' "$S" || falha "pasta /etc/beta precisa ir para o registro"
# Sem confirmacao interativa e sem --assumir-sim, recusa (nao segue em silencio).
grep -q 'sem terminal para confirmar' "$S" || falha "confirmar() deve recusar sem terminal"

echo "instalar-debian: ok"
