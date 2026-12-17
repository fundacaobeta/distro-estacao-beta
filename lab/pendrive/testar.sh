#!/bin/sh
# Teste curto de lab/pendrive para `make test-lab`. POSIX sh, sem rede e sem Docker por padrao.
#   BETA_COM_DOCKER=1  roda tambem os testes em contêiner (gravador no Linux com exFAT e minisign; live-build config)
# Em macOS e Linux. Grava so em pastas temporarias e em um disco virtual (hdiutil no macOS). Nunca toca em dispositivo real.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
cd "$AQUI"
falhas=0
erro() { echo "FALHA: $*" >&2; falhas=$((falhas + 1)); }
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-testar.XXXXXX"); trap 'rm -rf "$T"' EXIT

# 1. Sintaxe
for f in testar.sh live/lb-config.sh live/montar-fat.sh live/construir.sh live/hooks/0100-beta.hook.chroot imagens/dividir.sh imagens/converter-qcow2.sh \
         imagens/montar-release.sh imagens/liberar-espaco-runner.sh imagens/debian/gerar-mkosi.sh construir-local.sh testes/live-conteiner.sh \
         live/includes.chroot/usr/libexec/beta/pendrive/beta-ro live/includes.chroot/usr/libexec/beta/pendrive/beta-modo-pendrive; do
  sh -n "$f" || erro "sintaxe sh: $f"
done
if command -v bash >/dev/null 2>&1; then
  for f in preparar-pendrive.sh imagens/gerar-ativo.sh live/teste-boot.sh modulos/11-pendrive-candidatas.sh lib/candidata.sh \
           live/includes.chroot/usr/libexec/beta/pendrive/beta-menu testes/gravador.sh testes/gerar-fixtures.sh testes/gravador-conteiner.sh; do
    bash -n "$f" || erro "sintaxe bash: $f"
  done
fi
for f in lib/dispositivo.py lib/manifesto.py lib/gpt.py; do python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$f" || erro "python: $f"; done
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' esquema/beta.pendrive.v1.schema.json || erro "esquema JSON invalido"

# 2. Edicao Comum: arquivos presentes, com FROM, e lista de pacotes do Debian coerente com o mkosi gerado
for b in debian fedora-bootc alma-atomic; do
  f="$RAIZ/estacao/imagens/$b/Containerfile.comum"
  [ -s "$f" ] && grep -q '^FROM ' "$f" || erro "Containerfile.comum ausente ou sem FROM: $b"
  grep -q 'comum/rootfs/' "$f" || erro "Containerfile.comum nao reaproveita a camada comum: $b"
  grep -q 'plasma-desktop' "$f" || erro "Containerfile.comum sem Plasma: $b"
done
for ed in lite comum; do
  sh imagens/debian/gerar-mkosi.sh "$ed" "$T/mkosi-$ed" >/dev/null || erro "gerar-mkosi.sh $ed"
  grep -q '^Packages=systemd' "$T/mkosi-$ed/mkosi.conf" && grep -q 'linux-image-amd64' "$T/mkosi-$ed/mkosi.conf" || erro "mkosi.conf $ed sem pacotes ou kernel"
done
grep -q 'sddm' "$T/mkosi-comum/mkosi.conf" && ! grep -q 'lightdm' "$T/mkosi-comum/mkosi.conf" || erro "mkosi comum deveria ter sddm e nao lightdm"
grep -q 'lightdm' "$T/mkosi-lite/mkosi.conf" || erro "mkosi lite deveria ter lightdm"

# 3. Manifesto, gravador (recusas e hash), GPT e capacidade
if command -v zstd >/dev/null 2>&1; then
  mkdir -p "$T/p"; bash testes/gerar-fixtures.sh "$T/p" >/dev/null || erro "gerar-fixtures"
  python3 lib/manifesto.py validar "$T/p/manifesto.json" --pasta "$T/p" >/dev/null || erro "manifesto de teste invalido"
  python3 lib/manifesto.py capacidade >/dev/null || erro "tabela de capacidade"
  BETA_PENDRIVE_SO_RECUSAS=1 bash testes/gravador.sh >"$T/gravador.txt" 2>&1 || { tail -15 "$T/gravador.txt" >&2; erro "testes do gravador"; }
  tail -1 "$T/gravador.txt"
  # grava num disco virtual quando da (macOS: hdiutil; Linux: so como root, com losetup e exFAT)
  if [ "$(uname -s)" = Darwin ]; then
    BETA_PENDRIVE_RESERVA_MIB=8 BETA_PENDRIVE_FOLGA_MIB=3 bash preparar-pendrive.sh --pasta "$T/p" --sem-assinatura --alvo-arquivo "$T/alvo.img" --executar >"$T/grava.txt" 2>&1 \
      && grep -q '^PRONTO' "$T/grava.txt" || { tail -8 "$T/grava.txt" >&2; erro "gravacao em disco virtual (hdiutil)"; }
  fi
else
  echo "aviso: sem zstd, testes do gravador pulados" >&2
fi
python3 lib/gpt.py escrever "$T/g.img" --tamanho-bytes 1048576 2>/dev/null && erro "gpt.py deveria falhar num arquivo que nao existe" || true
: > "$T/g.img"; python3 -c 'import sys; open(sys.argv[1],"wb").truncate(8*1024*1024)' "$T/g.img"
python3 lib/gpt.py escrever "$T/g.img" --tamanho-bytes 8388608 --particao A:esp:2048:4096 --particao B:dados:6144:8000 | grep -q '^B' || erro "gpt.py escrever/ler"

# 4. Candidatas: argumentos do QEMU e modulo 11 (sem KVM aqui, entao o modulo deve pular com motivo e gerar JSONL valido)
bash -c '
  . lib/candidata.sh
  args=$(cand_qemu_args /s.qcow2 2048 1 22222 /serial.txt /c.fd /v.fd Y2hhdmU= | tr "\n" " ")
  for p in "-enable-kvm" "-m 2048" "secure,value=on" "hostfwd=tcp:127.0.0.1:22222-:22" "if=pflash,format=raw,readonly=on,file=/c.fd" "file=/s.qcow2,if=virtio,format=qcow2" "io.systemd.credential.binary:ssh.authorized_keys.root=Y2hhdmU="; do
    case "$args" in *"$p"*) ;; *) echo "faltou no qemu: $p" >&2; exit 1 ;; esac
  done
  case "$args" in *"-m 4096"*) exit 1 ;; esac
  args0=$(cand_qemu_args /s.qcow2 4096 0 1 /x /c /v c | tr "\n" " "); case "$args0" in *"secure,value=on"*) echo "SB indevido" >&2; exit 1 ;; esac
' || erro "cand_qemu_args"
BANCADA_SAIDA_BASE="$T/saida" BETA_PENDRIVE_IMAGENS="$T/nao-existe" bash modulos/11-pendrive-candidatas.sh >"$T/m11.txt" 2>&1 || erro "modulo 11 deveria sair com 0 ao pular"
if [ -f "$RAIZ/lab/bancada-x86/validar_bancada.py" ]; then
  python3 "$RAIZ/lab/bancada-x86/validar_bancada.py" --privacidade "$T/saida" >"$T/val.txt" 2>&1 || { cat "$T/val.txt" >&2; erro "JSONL do modulo 11 fora do esquema beta.bancada/v1"; }
fi

# 5. Workflow: so disparo manual e tag, acoes fixadas por SHA, sem chave no repositorio
W="$RAIZ/.github/workflows/pendrive.yml"
[ -f "$W" ] || erro "falta $W"
if [ -f "$W" ]; then
  grep -E '^\s*-?\s*uses:' "$W" | grep -vE '@[0-9a-f]{40}( |$)' && erro "acao do workflow sem SHA fixado"
  grep -qE '^\s+workflow_dispatch:' "$W" || erro "workflow sem workflow_dispatch"
  grep -qE 'pull_request|schedule:|branches:' "$W" && erro "workflow nao deve disparar em PR, agenda ou push de branch"
  grep -q "PENDRIVE_ASSINAR == 'true'" "$W" || erro "assinatura deveria estar desativada ate PENDRIVE_ASSINAR=true"
fi
if grep -rIl -e 'BEGIN [A-Z ]*PRIVATE KEY' -e 'untrusted comment: minisign encrypted secret key' "$AQUI" "$W" 2>/dev/null | grep -v 'testar.sh' | grep -q .; then erro "possivel chave privada no repositorio"; fi
if grep -rIn '/Users/' "$AQUI" "$W" 2>/dev/null | grep -v 'testar.sh' | grep -v 'RESULTADOS-DO-MAC.md' | grep -q .; then erro "caminho absoluto de maquina em lab/pendrive"; fi

# 6. Imagens: o teste da area continua passando
BETA_COM_DOCKER=0 sh "$RAIZ/estacao/imagens/testar.sh" >/dev/null || erro "estacao/imagens/testar.sh"

# 7. Opcional: contêineres
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  sh testes/gravador-conteiner.sh >"$T/c1.txt" 2>&1 && tail -1 "$T/c1.txt" || { tail -10 "$T/c1.txt" >&2; erro "gravador no contêiner"; }
  sh testes/live-conteiner.sh >"$T/c2.txt" 2>&1 && tail -2 "$T/c2.txt" || { tail -10 "$T/c2.txt" >&2; erro "live-build config"; }
fi

[ "$falhas" -eq 0 ] && echo "pendrive: ok" || { echo "pendrive: $falhas falha(s)" >&2; exit 1; }
