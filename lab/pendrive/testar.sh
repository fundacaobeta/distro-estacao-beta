#!/bin/sh
# Teste curto de lab/pendrive para `make test-lab`. POSIX sh, sem rede e sem Docker por padrao.
#   BETA_COM_DOCKER=1  roda tambem os testes em contêiner (gravador no Linux com FAT32 e minisign; layout, menu, udev, isolamento, overlay; receitas de initramfs;
#                      grub-script-check do menu com a entrada Escolar)
# Em macOS e Linux. Grava so em pastas temporarias e em um disco virtual (hdiutil no macOS). Nunca toca em dispositivo real.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
cd "$AQUI"
falhas=0
erro() { echo "FALHA: $*" >&2; falhas=$((falhas + 1)); }
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-testar.XXXXXX"); trap 'rm -rf "$T"' EXIT

# 1. Sintaxe
R=imagens/pendrive/rootfs/usr/libexec/beta/pendrive
for f in testar.sh imagens/dividir.sh imagens/montar-release.sh imagens/liberar-espaco-runner.sh construir-local.sh boot/gerar-esp.sh \
         "$R/beta-isolar" "$R/beta-modo-pendrive" "$R/beta-edicao"; do
  sh -n "$f" || erro "sintaxe sh: $f"
done
if command -v bash >/dev/null 2>&1; then
  for f in preparar-pendrive.sh imagens/gerar-candidata.sh boot/teste-boot.sh boot/teste-boot-imagem.sh imagem-8gb.sh testes/imagem-8gb.sh modulos/11-candidata-nativa.sh "$R/beta-menu" \
           testes/gravador.sh testes/criterios.sh testes/escolar.sh testes/gerar-fixtures.sh testes/gravador-conteiner.sh testes/boot-conteiner.sh testes/initramfs-conteiner.sh; do
    bash -n "$f" || erro "sintaxe bash: $f"
  done
fi
for f in lib/dispositivo.py lib/manifesto.py lib/gpt.py; do python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$f" || erro "python: $f"; done
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' esquema/beta.pendrive.v2.schema.json || erro "esquema JSON invalido"
[ ! -e esquema/beta.pendrive.v1.schema.json ] || erro "o esquema v1 devia estar em obsoleto/"

# 2. Edicao Comum: arquivos presentes, com FROM, e lista de pacotes do Debian coerente com o mkosi gerado
for b in debian fedora-bootc alma-atomic; do
  f="$RAIZ/estacao/imagens/$b/Containerfile.comum"
  [ -s "$f" ] && grep -q '^FROM ' "$f" || erro "Containerfile.comum ausente ou sem FROM: $b"
  grep -q 'comum/rootfs/' "$f" || erro "Containerfile.comum nao reaproveita a camada comum: $b"
  grep -q 'plasma-desktop' "$f" || erro "Containerfile.comum sem Plasma: $b"
done
# camada do pendrive: Containerfiles com o mecanismo de raiz live, isolamento e servicos habilitados
for f in imagens/pendrive/Containerfile.debian imagens/pendrive/Containerfile.rpm; do
  grep -q '^FROM ' "$f" && grep -q 'beta-isolar.service' "$f" && grep -q 'swap.target' "$f" && grep -q ': > /etc/fstab' "$f" || erro "$f sem FROM, beta-isolar, swap.target ou fstab vazio"
done
grep -q 'live-boot' imagens/pendrive/Containerfile.debian && grep -q 'dmsquash-live' imagens/pendrive/Containerfile.rpm || erro "camada sem live-boot (Debian) ou dmsquash-live (Fedora e Alma)"
grep -q 'non-free-firmware' imagens/pendrive/Containerfile.debian && grep -q 'linux-firmware' imagens/pendrive/Containerfile.rpm || erro "firmware de laboratorio ausente da camada"
for u in beta-isolar beta-modo-pendrive beta-bancada beta-pronto; do [ -s "imagens/pendrive/rootfs/usr/lib/systemd/system/$u.service" ] || erro "falta a unidade $u.service"; done
if command -v udevadm >/dev/null 2>&1 && udevadm verify --help >/dev/null 2>&1; then udevadm verify imagens/pendrive/rootfs/usr/lib/udev/rules.d/60-beta-isolamento.rules >/dev/null 2>&1 || erro "udevadm verify reprovou a regra de isolamento"; fi
if command -v grub-script-check >/dev/null 2>&1; then :; fi

# 3. Manifesto, gravador (recusas e hash), GPT e capacidade
if command -v zstd >/dev/null 2>&1; then
  mkdir -p "$T/p"; bash testes/gerar-fixtures.sh "$T/p" >/dev/null || erro "gerar-fixtures"
  python3 lib/manifesto.py validar "$T/p/manifesto.json" --pasta "$T/p" >/dev/null || erro "manifesto de teste invalido"
  python3 lib/manifesto.py capacidade >/dev/null || erro "tabela de capacidade"
  python3 lib/manifesto.py grub "$T/p/manifesto.json" --ids debian-lite,alma-atomic-lite > "$T/grub.cfg" || erro "menu do GRUB"
  grep -c '^menuentry' "$T/grub.cfg" | grep -qx 2 || erro "menu deveria ter uma entrada por candidata"
  if command -v grub-script-check >/dev/null 2>&1; then grub-script-check "$T/grub.cfg" || erro "grub-script-check reprovou o menu"; fi
  BETA_PENDRIVE_SO_RECUSAS=1 bash testes/gravador.sh >"$T/gravador.txt" 2>&1 || { tail -15 "$T/gravador.txt" >&2; erro "testes do gravador"; }
  tail -1 "$T/gravador.txt"
  bash testes/criterios.sh >"$T/criterios.txt" 2>&1 || { tail -15 "$T/criterios.txt" >&2; erro "criterios de aceite (menu, udev, isolamento)"; }
  tail -1 "$T/criterios.txt"
  # edicao Escolar: entrada a mais no menu sobre a Lite, mesmos arquivos, /run/beta/edicao e registro na bancada
  bash testes/escolar.sh >"$T/escolar.txt" 2>&1 || { grep -E 'FALHA|nao rodou' "$T/escolar.txt" >&2; erro "edicao Escolar no pendrive"; }
  tail -1 "$T/escolar.txt"
  # imagem de 8 GB para Windows (recusas em qualquer sistema; simulacao e gravacao em arquivo so no macOS)
  bash testes/imagem-8gb.sh >"$T/img8.txt" 2>&1 || { tail -15 "$T/img8.txt" >&2; erro "imagem-8gb.sh"; }
  tail -1 "$T/img8.txt"
  # grava num disco virtual quando da (macOS: hdiutil; Linux: so como root, com losetup e exFAT)
  if [ "$(uname -s)" = Darwin ]; then
    BETA_PENDRIVE_RESERVA_MIB=40 BETA_PENDRIVE_FOLGA_MIB=3 BETA_PENDRIVE_BOOT_MIN_MIB=40 bash preparar-pendrive.sh --pasta "$T/p" --sem-assinatura --alvo-arquivo "$T/alvo.img" --tamanho-alvo-mib 200 --executar >"$T/grava.txt" 2>&1 \
      && grep -q '^PRONTO' "$T/grava.txt" || { tail -8 "$T/grava.txt" >&2; erro "gravacao em disco virtual (hdiutil)"; }
  fi
else
  echo "aviso: sem zstd, testes do gravador pulados" >&2
fi
python3 lib/gpt.py escrever "$T/nao-existe.img" --tamanho-bytes 1048576 2>/dev/null && erro "gpt.py deveria falhar num arquivo que nao existe" || true
: > "$T/g.img"; python3 -c 'import sys; open(sys.argv[1],"wb").truncate(8*1024*1024)' "$T/g.img"
python3 lib/gpt.py escrever "$T/g.img" --tamanho-bytes 8388608 --particao A:esp:2048:4096 --particao B:dados:6144:8000 | grep -q '^B' || erro "gpt.py escrever/ler"

# 4. Modulo 11 (candidata nativa): fora de uma candidata deve pular com motivo e gerar JSONL valido
BANCADA_SAIDA_BASE="$T/saida" BETA_PENDRIVE_ID_ARQ="$T/nao-existe" bash modulos/11-candidata-nativa.sh >"$T/m11.txt" 2>&1 || erro "modulo 11 deveria sair com 0 ao pular"
if [ -f "$RAIZ/lab/bancada-x86/validar_bancada.py" ]; then
  python3 "$RAIZ/lab/bancada-x86/validar_bancada.py" --privacidade "$T/saida" >"$T/val.txt" 2>&1 || { cat "$T/val.txt" >&2; erro "JSONL do modulo 11 fora do esquema beta.bancada/v1"; }
fi
# o isolamento: sem disco interno e sem pendrive, o beta-isolar nao pode quebrar (so le /sys e o blkid)
BETA_ISOLAR_SYS="$T/sys" BETA_ISOLAR_RUN="$T/run" sh "$R/beta-isolar" >/dev/null 2>&1 || erro "beta-isolar quebrou sem discos"

# 5. Workflow: so disparo manual e tag, acoes fixadas por SHA, sem chave no repositorio
W="$RAIZ/.github/workflows/pendrive.yml"
[ -f "$W" ] || erro "falta $W"
if [ -f "$W" ]; then
  grep -E '^\s*-?\s*uses:' "$W" | grep -vE '@[0-9a-f]{40}( |$)' && erro "acao do workflow sem SHA fixado"
  grep -qE '^\s+workflow_dispatch:' "$W" || erro "workflow sem workflow_dispatch"
  grep -qE 'pull_request|schedule:|branches:|^  push:|tags:' "$W" && erro "workflow nao deve disparar em PR, agenda ou push de branch"
  grep -q '^  imagem-8gb:' "$W" || erro "workflow sem o job imagem-8gb"
  grep -q 'teste-boot-imagem.sh' "$W" || erro "job imagem-8gb sem o teste de boot da imagem final"
  grep -q "inputs.publicar != true" "$W" || erro "a imagem de laboratorio nao pode ir para um release publicado"
  grep -q "PENDRIVE_ASSINAR == 'true'" "$W" || erro "assinatura deveria estar desativada ate PENDRIVE_ASSINAR=true"
fi
if grep -rIl -e 'BEGIN [A-Z ]*PRIVATE KEY' -e 'untrusted comment: minisign encrypted secret key' "$AQUI" "$W" 2>/dev/null | grep -v 'testar.sh' | grep -q .; then erro "possivel chave privada no repositorio"; fi
if grep -rIn '/Users/' "$AQUI" "$W" 2>/dev/null | grep -v 'testar.sh' | grep -v 'RESULTADOS-DO-MAC.md' | grep -v '/obsoleto/' | grep -q .; then erro "caminho absoluto de maquina em lab/pendrive"; fi

# 6. Imagens: o teste da area continua passando
BETA_COM_DOCKER=0 sh "$RAIZ/estacao/imagens/testar.sh" >/dev/null || erro "estacao/imagens/testar.sh"

# 7. Opcional: contêineres
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  sh testes/gravador-conteiner.sh >"$T/c1.txt" 2>&1 && tail -1 "$T/c1.txt" || { tail -10 "$T/c1.txt" >&2; erro "gravador no contêiner"; }
  bash testes/boot-conteiner.sh >"$T/c2.txt" 2>&1 && tail -1 "$T/c2.txt" || { tail -15 "$T/c2.txt" >&2; erro "layout, menu, udev, isolamento e overlay em contêiner"; }
  bash testes/initramfs-conteiner.sh >"$T/c3.txt" 2>&1 && grep -c 'receita' "$T/c3.txt" | sed 's/^/receitas de initramfs ok: /' || { tail -15 "$T/c3.txt" >&2; erro "receita do initramfs"; }
fi

[ "$falhas" -eq 0 ] && echo "pendrive: ok" || { echo "pendrive: $falhas falha(s)" >&2; exit 1; }

# Regressão: o repositório usa objetos SHA-256 (commit com 64 hex). O validador do manifesto aceitava só até 40
# (SHA-1), e o gravador recusava todo manifesto gerado no CI com o commit real.
python3 -c "import sys; sys.path.insert(0, '$AQUI/lib'); import manifesto as m; assert m.COMMIT.match('a'*64) and m.COMMIT.match('a'*40) and not m.COMMIT.match('a'*65)" \
  && echo "ok   commit SHA-256 (64 hex) aceito no manifesto" || { echo "FALHA commit SHA-256 recusado no manifesto"; exit 1; }
