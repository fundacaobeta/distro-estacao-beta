#!/bin/sh
# Valida pesquisa/componentes/licencas.yaml. Sem rede, sem Docker.
set -eu
aqui=$(cd "$(dirname "$0")" && pwd)
raiz=$(cd "$aqui/../.." && pwd)
py=python3
[ -x "$raiz/.venv/bin/python" ] && py="$raiz/.venv/bin/python"
exec "$py" - "$aqui/licencas.yaml" <<'PY'
import sys, yaml
dados = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
itens = dados["componentes"]
VEREDITOS = {"custo zero ok", "ok com ressalva", "fora"}
CAMPOS = ["nome", "spdx", "paga", "paga_detalhe", "atende_beta", "versao", "data",
          "mudou_licenca_3anos", "linguagem", "ram_minima", "veredito", "motivo", "fontes"]
OBRIGATORIOS = """keycloak freeipa samba sssd midpoint guacamole openbao step-ca fleet headwind-mdm
nanomdm micromdm ansible awx glpi glpi-agent meshcentral rustdesk-server foreman openscap
scap-security-guide wazuh osquery packetfence freeradius opnsense unbound squid wireguard
netbird headscale suricata zeek grafana prometheus zabbix loki victorialogs netbox oxidized
restic bareos proxmox-ve proxmox-backup-server ceph openzfs dfir-iris opa conftest clevis tang
teleport vaultwarden""".split()
erros = []
for i in OBRIGATORIOS:
    if i not in itens:
        erros.append(f"{i}: ausente")
for i, c in itens.items():
    for campo in CAMPOS:
        if campo not in c or c[campo] in (None, "", []):
            erros.append(f"{i}: campo '{campo}' vazio ou ausente")
    if c.get("veredito") not in VEREDITOS:
        erros.append(f"{i}: veredito inválido: {c.get('veredito')!r}")
    f = c.get("fontes") or []
    if not isinstance(f, list) or not f or not all(isinstance(u, str) and u.startswith("https://") for u in f):
        erros.append(f"{i}: fontes precisa ser lista de URLs https")
    if c.get("veredito") in ("ok com ressalva", "fora") and len(str(c.get("motivo", ""))) < 20:
        erros.append(f"{i}: veredito com ressalva ou fora exige motivo")
if erros:
    print("\n".join(erros)); sys.exit(1)
cont = {}
for c in itens.values():
    cont[c["veredito"]] = cont.get(c["veredito"], 0) + 1
print(f"ok: {len(itens)} componentes", cont)
PY
