#!/bin/sh
# Teste curto da imagem do servidor. Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 também roda o verificador estático nas imagens já construídas (docker run --rm; PREFIXO, ROTULO, BASES).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "ok   $1"; }
erro() { echo "ERRO $1"; falhas=$((falhas+1)); }

# 1. Sintaxe
for s in testar.sh comum/rootfs/usr/libexec/beta/verificar-servidor comum/rootfs/usr/libexec/beta/backup-restic comum/rootfs/usr/libexec/beta/endurecer-cis; do
  sh -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"
done
if command -v bash >/dev/null 2>&1; then
  for s in construir.sh provar.sh varrer-scap.sh; do bash -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"; done
fi
python3 -c 'import ast,sys;ast.parse(open(sys.argv[1]).read())' resumir-scap.py && ok "sintaxe resumir-scap.py" || erro "sintaxe resumir-scap.py"
python3 -c 'import json;json.load(open("comum/rootfs/etc/docker/daemon.json"))' && ok "daemon.json válido" || erro "daemon.json inválido"

# 2. Containerfiles: base fixada por digest, sem desktop, com o verificador no último passo de validação
for b in debian fedora-bootc alma-bootc; do
  c="$b/Containerfile"
  [ -s "$c" ] || { erro "ausente: $c"; continue; }
  grep -Eq '^ARG BASE=.*@sha256:[0-9a-f]{64}$' "$c" && ok "$b: base por digest" || erro "$b: base sem digest"
  grep -q 'verificar-servidor' "$c" && ok "$b: roda o verificador" || erro "$b: sem verificador"
  grep -Eqi '(^|[^a-z])(xorg|lightdm|xfce|gnome|plasma|chromium)' "$c" && erro "$b: traz componente de desktop" || ok "$b: sem desktop"
  if [ "$b" = alma-bootc ]; then grep -q 'docker-ce' "$c" && ok "$b: Docker CE (Apache-2.0), o Alma não tem moby" || erro "$b: sem Docker"
  else grep -Eq 'podman-docker|docker-ce' "$c" && erro "$b: motor de contêiner fora do plano" || ok "$b: motor Docker da própria distro"; fi
done
grep -q 'bootc container lint' fedora-bootc/Containerfile && ok "fedora-bootc: bootc container lint" || erro "fedora-bootc sem bootc container lint"
grep -Eq '^ARG SSG_SHA512=[0-9a-f]{128}$' debian/Containerfile && ok "debian: SSG conferido por SHA-512" || erro "debian: SSG sem SHA-512"
grep -q 'WAZUH_CHAVE=0DCFCA5547B19D2A6099506096B3EE5F29111145' debian/Containerfile fedora-bootc/Containerfile && ok "chave Wazuh por impressão digital" || erro "chave Wazuh sem impressão digital"

# 3. Regras do firewall e do SSH (estáticas)
N=comum/rootfs/etc/beta/servidor.nft
grep -q 'policy drop' "$N" && ok "nft: entrada com policy drop" || erro "nft: sem policy drop"
grep -q 'tcp dport 22 ip saddr @gestao4' "$N" && ok "nft: SSH só da rede de gestão" || erro "nft: regra do SSH ausente"
grep -Eq 'tcp dport 22 (ct state new )?accept' "$N" && erro "nft: SSH aberto para todos" || ok "nft: SSH não está aberto para todos"
grep -v '^ *#' "$N" | grep -q 'flush ruleset' && erro "nft: flush ruleset apagaria as tabelas do Docker" || ok "nft: não apaga as tabelas do Docker"
grep -Eq '^define REDE_GESTAO_V4 = \{ 127\.0\.0\.0/8 \}' comum/rootfs/etc/beta/rede-gestao.nft && ok "rede de gestão padrão: só loopback (fecha por padrão)" || erro "rede de gestão padrão inesperada"
S=comum/rootfs/etc/ssh/sshd_config.d/10-beta-servidor.conf
for d in "PasswordAuthentication no" "KbdInteractiveAuthentication no" "PermitRootLogin no" "AuthenticationMethods publickey" "PubkeyAuthentication yes" "AllowGroups beta-gestao"; do
  grep -qx "$d" "$S" && ok "sshd: $d" || erro "sshd: falta '$d'"
done
grep -q -e '-e 2' comum/rootfs/etc/audit/rules.d/99-finalizar.rules && ok "auditd: regras imutáveis (-e 2)" || erro "auditd: sem -e 2"
grep -q 'ip_forward' comum/rootfs/etc/sysctl.d/60-beta-servidor.conf && grep -v '^#' comum/rootfs/etc/sysctl.d/60-beta-servidor.conf | grep -q 'ip_forward *= *0' && erro "sysctl desliga ip_forward (quebra o Docker)" || ok "sysctl não desliga ip_forward"

# 4. Sem caminho absoluto de máquina nem segredo
if grep -rIE '/Users/|/home/[a-z]+/|BEGIN (RSA|OPENSSH|EC) PRIVATE KEY' --exclude=testar.sh --exclude-dir=saida . >/dev/null 2>&1; then erro "caminho absoluto ou chave privada"; else ok "sem caminho absoluto nem chave privada"; fi
[ -z "$(find comum/rootfs/etc/ssh/authorized_keys.d -type f 2>/dev/null)" ] && ok "nenhuma chave SSH na imagem" || erro "há chave SSH na imagem"

# 5. Resultados registrados (as provas rodam à parte: provar.sh e varrer-scap.sh)
for r in resultados/prova-*.txt; do
  [ -f "$r" ] || continue
  grep -q '^== resultado: 0 falha' "$r" && ok "$r: 0 falhas" || erro "$r: com falhas"
done
for r in resultados/scap-*.txt; do
  [ -f "$r" ] || continue
  grep -q '^nota' "$r" && grep -q '^reprovadas' "$r" && ok "$r: tem nota e lista" || erro "$r: formato inesperado"
done

# 6. Opcional: verificador estático nas imagens construídas
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  PREFIXO=${PREFIXO:-beta-servidor}; ROTULO=${ROTULO:-base}; BASES=${BASES:-"debian fedora-bootc"}
  for b in $BASES; do
    docker run --rm --entrypoint /usr/libexec/beta/verificar-servidor "$PREFIXO/$b:$ROTULO" >/dev/null 2>&1 \
      && ok "verificador estático em $PREFIXO/$b:$ROTULO" || erro "verificador reprovou $PREFIXO/$b:$ROTULO"
  done
fi
[ "$falhas" -eq 0 ] && echo "servidor/imagem: ok" || { echo "servidor/imagem: $falhas falha(s)" >&2; exit 1; }
