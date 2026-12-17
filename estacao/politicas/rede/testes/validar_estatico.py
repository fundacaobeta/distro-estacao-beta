#!/usr/bin/env python3
"""Invariantes do firewall renderizado (sem rede, sem Docker, so biblioteca padrao).

Renderiza as tres edicoes e avalia as regras em ordem, como o nftables, para pacotes de
prova (DNS externo, DoH, VPN, SSH, pacote invalido, gestao). Nao compara texto do modelo:
uma regra reescrita ou reordenada passa se o resultado de seguranca for o mesmo.
Regra com "limit" so derruba parte dos pacotes: nao conta como bloqueio.
Condicao desconhecida vale como "talvez casa": um accept assim reprova, um drop assim e ignorado.

Uso: validar_estatico.py PASTA_REDE
"""
import os
import re
import subprocess
import sys
import tempfile

AQUI = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
falhas = []


def confere(ok, msg):
    print(("OK    " if ok else "FALHA ") + msg)
    if not ok:
        falhas.append(msg)


def conjunto(txt):
    """'{ 53, 853 }' ou '53' -> {'53', '853'}"""
    return {x.strip() for x in txt.strip().strip("{}").split(",") if x.strip()}


def le_cadeias(texto):
    cadeias = {}
    atual = None
    for l in texto.splitlines():
        l = l.strip()
        m = re.match(r"chain (\w+) \{", l)
        if m:
            atual = cadeias.setdefault(m.group(1), {"politica": None, "regras": []})
            continue
        if atual is None or not l or l.startswith("#"):
            continue
        m = re.match(r"type filter hook \w+ priority [-\d]+; policy (\w+);", l)
        if m:
            atual["politica"] = m.group(1)
        elif l == "}":
            atual = None
        elif not l.startswith(("set ", "type ")):
            atual["regras"].append(l)
    return cadeias


def avalia_regra(regra, p):
    """(casa, veredito, parcial). casa: True, False ou None (talvez)."""
    m = re.search(r"\b(accept|drop)\s*$", regra)
    if not m:
        return False, None, False
    veredito = m.group(1)
    txt = regra[: m.start()]
    parcial = bool(re.search(r"\blimit rate\b", txt))
    txt = re.sub(r'log prefix "[^"]*"|limit rate \S+|\bcounter\b', " ", txt).strip()
    casa = True
    while txt:
        r = None
        for pad, f in PREDICADOS:
            r = re.match(pad, txt)
            if r:
                v = f(r, p)
                txt = txt[r.end():].strip()
                break
        if r is None:
            v = None
            txt = txt.split(None, 1)[1] if len(txt.split(None, 1)) > 1 else ""
        if v is False:
            return False, veredito, parcial
        if v is None:
            casa = None
    return casa, veredito, parcial


def _porta(r, p):
    proto, _, val = r.group(1), r.group(2), r.group(3)
    alvo = p["dport"] if r.group(2) == "dport" else p["sport"]
    if proto in ("tcp", "udp") and p["proto"] != proto:
        return False
    if p["proto"] not in ("tcp", "udp"):
        return False
    return str(alvo) in conjunto(val)


PREDICADOS = [
    (r'(i|o)ifname "(\w+)"', lambda r, p: p["iface"] == r.group(2)),
    (r"ct state ([\w,]+)", lambda r, p: p["ct"] in r.group(1).split(",")),
    (r"ip(6?) (saddr|daddr) @(\w+)", lambda r, p: (p["fam"] == (6 if r.group(1) else 4)) and p[r.group(2)] == r.group(3)),
    (r"ip6 saddr \S+", lambda r, p: None),
    (r"icmp(v6)? type (\{[^}]*\}|\w+)", lambda r, p: False),
    (r"meta l4proto (\{[^}]*\}|\w+)", lambda r, p: p["proto"] in conjunto(r.group(1))),
    (r"ip protocol (\{[^}]*\}|\w+)", lambda r, p: p["fam"] == 4 and p["proto"] in conjunto(r.group(1))),
    (r"(tcp|udp|th) (dport|sport) (\{[^}]*\}|\d+)", _porta),
]


def veredito(cadeia, **kw):
    p = {"iface": "eth0", "fam": 4, "proto": "tcp", "sport": 40000, "dport": 0, "ct": "new", "saddr": None, "daddr": None}
    p.update(kw)
    for regra in cadeia["regras"]:
        casa, v, parcial = avalia_regra(regra, p)
        if casa is False or v is None:
            continue
        if parcial and v == "drop":
            continue  # derruba so parte dos pacotes
        if casa is None and v == "drop":
            continue
        return v if casa else "accept?"
    return cadeia["politica"]


def sondas_saida():
    for proto in ("tcp", "udp"):
        for porta in (53, 853):
            yield f"DNS externo {proto}/{porta} (IPv4)", dict(proto=proto, dport=porta), "drop"
            yield f"DNS externo {proto}/{porta} (IPv6)", dict(proto=proto, dport=porta, fam=6), "drop"
        for porta in (443, 784, 853, 8853):
            yield f"DoH/DoT/DoQ IPv4 {proto}/{porta}", dict(proto=proto, dport=porta, daddr="doh4"), "drop"
            yield f"DoH/DoT/DoQ IPv6 {proto}/{porta}", dict(proto=proto, dport=porta, daddr="doh6", fam=6), "drop"
        for porta in (1194, 1701):
            yield f"VPN {proto}/{porta}", dict(proto=proto, dport=porta), "drop"
    for porta in (500, 4500, 51820):
        yield f"VPN udp/{porta}", dict(proto="udp", dport=porta), "drop"
    for porta in (1723, 9001, 9030):
        yield f"VPN tcp/{porta}", dict(proto="tcp", dport=porta), "drop"
    for proto in ("gre", "esp", "ah"):
        yield f"VPN protocolo {proto}", dict(proto=proto, dport=None), "drop"
    yield "DNS do resolvedor do tenant (IPv4)", dict(proto="udp", dport=53, daddr="dns4"), "accept"
    yield "DNS do resolvedor do tenant (IPv6)", dict(proto="udp", dport=53, daddr="dns6", fam=6), "accept"
    for porta in (443, 1514, 1515):
        yield f"gestao tcp/{porta} para @gestao4", dict(dport=porta, daddr="gestao4"), "accept"


def sondas_entrada():
    for porta in (22, 23, 80, 443, 445, 3389, 5900):
        yield f"tcp/{porta} de origem qualquer", dict(dport=porta, saddr=None), "drop"
    yield "SSH da rede da TI", dict(dport=22, saddr="ti_ssh4"), "accept"
    yield "pacote invalido (resposta de DHCP)", dict(proto="udp", sport=67, dport=68, ct="invalid"), "drop"
    yield "pacote invalido (SSH da TI)", dict(dport=22, saddr="ti_ssh4", ct="invalid"), "drop"
    yield "resposta de conexao estabelecida", dict(sport=443, dport=50000, ct="established"), "accept"


tmp = tempfile.mkdtemp()
for ed in ("lite", "comum", "escolar"):
    r = subprocess.run(["sh", os.path.join(AQUI, "renderizar.sh"), "--edicao", ed, "--vars", os.path.join(AQUI, "exemplo.env"), "--saida", os.path.join(tmp, ed)], capture_output=True, text=True)
    if r.returncode != 0:
        confere(False, f"[{ed}] renderizacao: {r.stderr.strip()[:200]}")
        continue
    cadeias = le_cadeias(open(os.path.join(tmp, ed, "beta.nft")).read())
    ent, sai = cadeias.get("entrada"), cadeias.get("saida")
    confere(bool(ent and sai), f"[{ed}] cadeias entrada e saida existem")
    if not (ent and sai):
        continue
    confere(ent["politica"] == "drop", f"[{ed}] entrada: politica padrao drop")
    for nome, kw, esperado in sondas_entrada():
        v = veredito(ent, **kw)
        confere(v == esperado, f"[{ed}] entrada: {nome} -> {esperado} (resultado: {v})")
    for nome, kw, esperado in sondas_saida():
        v = veredito(sai, **kw)
        confere(v == esperado, f"[{ed}] saida: {nome} -> {esperado} (resultado: {v})")
    # Gestao (1514/1515): toda regra que aceita essas portas fica limitada ao conjunto da gestao.
    for regra in sai["regras"]:
        if regra.endswith("accept") and re.search(r"\b151[45]\b", regra):
            confere("daddr @gestao4" in regra, f"[{ed}] saida: aceite de 1514/1515 limitado a @gestao4: {regra}")
    # Entrada: toda regra que aceita porta de destino exige origem restrita a um conjunto
    for regra in ent["regras"]:
        if regra.endswith("accept") and re.search(r"(tcp|th) dport", regra):
            confere("saddr @" in regra, f"[{ed}] entrada: aceite de porta tcp exige origem em conjunto: {regra}")

print(f"\nResumo rede estatico: {len(falhas)} falha(s)")
sys.exit(1 if falhas else 0)
