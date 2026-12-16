#!/bin/sh
# Prova a beta-firstboot.service sob um systemd de verdade (PID 1 de um conteiner privilegiado da
# imagem de teste): condicao do manifesto, ordem, execucao uma vez, recusa do manifesto adulterado.
# Nao prova boot real (kernel, initramfs, SELinux com politica carregada): isso e [humano].
# Uso: prova-systemd.sh IMAGEM   (a imagem traz firstboot, esquema, catalogo e politicas: Containerfile.trecho)
# Cria e remove so contêineres e uma pasta temporaria com o prefixo beta-instalador-.
set -eu
IMG=${1:?imagem}
RAIZ=$(cd "$(dirname "$0")/../../../.." && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/beta-instalador-systemd-XXXXXX")
MAN=$RAIZ/estacao/instalador/decisao/exemplos/manifesto-exemplo.json
CS=""
limpar() { for c in $CS; do docker rm -f "$c" >/dev/null 2>&1 || true; done; rm -rf "$TMP"; }
trap limpar EXIT
ok=0; falhas=0
confere() { if [ "$2" = "$3" ]; then echo "  ok   $1 ($3)"; ok=$((ok+1)); else echo "  FALHA $1: esperado '$3', veio '$2'"; falhas=$((falhas+1)); fi; }
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

sobe() {  # nome pasta-etc
  docker run -d --name "$1" --privileged --cgroupns=host -v "$2:/etc/estacao-beta" "$IMG" /usr/lib/systemd/systemd >/dev/null
  CS="$CS $1"
  i=0
  while [ $i -lt 60 ]; do
    e=$(docker exec "$1" systemctl is-system-running 2>/dev/null || true)
    case "$e" in running|degraded) return 0 ;; esac
    i=$((i+1)); sleep 1
  done
  echo "  systemd nao terminou de subir em 60 s (estado: ${e:-?})"; return 1
}

echo "== 1. manifesto integro"
mkdir -p "$TMP/ok"; cp "$MAN" "$TMP/ok/instalacao.json"; echo "$(sha "$MAN")  instalacao.json" > "$TMP/ok/instalacao.sha256"
sobe beta-instalador-sd-ok "$TMP/ok"
confere "systemd versao"             "$(docker exec beta-instalador-sd-ok systemctl --version | head -1 | cut -d' ' -f1-2)" "systemd 258"
confere "unidade ativa"              "$(docker exec beta-instalador-sd-ok systemctl is-active beta-firstboot.service)" active
confere "resultado da unidade"       "$(docker exec beta-instalador-sd-ok systemctl show -p Result --value beta-firstboot.service)" success
confere "marca de conclusao"         "$(docker exec beta-instalador-sd-ok test -f /var/lib/estacao-beta/firstboot.concluido && echo sim)" sim
confere "perfil no inventario"       "$(docker exec beta-instalador-sd-ok grep -c '"perfil": "escola"' /var/lib/estacao-beta/inventario/perfil.json)" 1
confere "politica: usbguard 0600"    "$(docker exec beta-instalador-sd-ok stat -c %a /etc/usbguard/usbguard-daemon.conf)" 600
confere "antes de systemd-user-sessions" "$(docker exec beta-instalador-sd-ok systemctl show -p Before --value beta-firstboot.service | tr ' ' '\n' | grep -c '^systemd-user-sessions.service$')" 1
echo "  journal:"; docker exec beta-instalador-sd-ok journalctl -u beta-firstboot.service -o cat --no-pager | sed 's/^/    /'
docker exec beta-instalador-sd-ok systemctl restart beta-firstboot.service
confere "reiniciar nao reaplica (condicao de concluido)" "$(docker exec beta-instalador-sd-ok systemctl show -p ConditionResult --value beta-firstboot.service)" no

echo "== 2. manifesto adulterado depois de instalado"
mkdir -p "$TMP/ruim"; sed 's/"escolar"/"comum"/' "$MAN" > "$TMP/ruim/instalacao.json"; cp "$TMP/ok/instalacao.sha256" "$TMP/ruim/"
sobe beta-instalador-sd-ruim "$TMP/ruim"
confere "unidade falhou"             "$(docker exec beta-instalador-sd-ruim systemctl is-failed beta-firstboot.service || true)" failed
confere "sem marca de conclusao"     "$(docker exec beta-instalador-sd-ruim test -f /var/lib/estacao-beta/firstboot.concluido && echo sim || echo nao)" nao
confere "politica nao aplicada"      "$(docker exec beta-instalador-sd-ruim test -e /etc/usbguard/usbguard-daemon.conf && echo sim || echo nao)" nao
echo "  journal:"; docker exec beta-instalador-sd-ruim journalctl -u beta-firstboot.service -o cat --no-pager | sed 's/^/    /'
confere "journal diz recusado"       "$(docker exec beta-instalador-sd-ruim journalctl -u beta-firstboot.service -o cat --no-pager | grep -c 'manifesto recusado')" 1

echo "== 3. sem manifesto (maquina que nao veio do instalador)"
mkdir -p "$TMP/vazio"
sobe beta-instalador-sd-vazio "$TMP/vazio"
confere "condicao nao cumprida"      "$(docker exec beta-instalador-sd-vazio systemctl show -p ConditionResult --value beta-firstboot.service)" no
confere "unidade inativa"            "$(docker exec beta-instalador-sd-vazio systemctl is-active beta-firstboot.service || true)" inactive

echo "== resultado: $ok ok, $falhas falhas"
[ "$falhas" = 0 ]
