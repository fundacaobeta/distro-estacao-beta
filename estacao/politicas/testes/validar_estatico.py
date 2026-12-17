#!/usr/bin/env python3
"""Validacao estatica das politicas (sem rede, sem Docker, sem privilegio).

Confere: JSON valido; INI/keyfile (dconf, kde, kioskrc); XML do Xfce; sintaxe basica de
regras do fapolicyd, USBGuard e polkit; render.py deterministico e sem politica repetida
entre arquivos, nas tres edicoes; e que instalar.sh grava os modos 0644/0755 (R16).

Uso: validar_estatico.py [RAIZ_DE_POLITICAS]
Saida: linhas OK/FALHA; codigo 1 se houver falha.
"""
import configparser
import filecmp
import glob
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

RAIZ = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
falhas = []


def confere(ok, msg):
    print(("OK    " if ok else "FALHA ") + msg)
    if not ok:
        falhas.append(msg)


def arquivos(padrao):
    return sorted(glob.glob(os.path.join(RAIZ, padrao), recursive=True))


def rel(p):
    return os.path.relpath(p, RAIZ)


# CA3 estacao/navegador-gerenciado (JSON valido em todos os arquivos de politica)
# JSON
for p in arquivos("**/*.json") + arquivos("**/*.json.exemplo"):
    try:
        json.load(open(p, encoding="utf-8")); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None, f"JSON valido: {rel(p)}" + (f" ({erro})" if erro else ""))

# INI / keyfile
for p in [os.path.join(RAIZ, "desktop/dconf/db/beta.d/00-travas")] + arquivos("desktop/kde/*") + [os.path.join(RAIZ, "desktop/xfce/kioskrc")]:
    cp = configparser.ConfigParser(interpolation=None, strict=True, delimiters=("=",))
    cp.optionxform = str
    try:
        cp.read(p, encoding="utf-8"); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None and (cp.sections() or "locks" in p), f"INI valido: {rel(p)}" + (f" ({erro})" if erro else ""))

# travas do dconf: toda chave travada existe nos valores
valores = open(os.path.join(RAIZ, "desktop/dconf/db/beta.d/00-travas")).read()
chaves = set()
sec = None
for l in valores.splitlines():
    m = re.match(r"\[(.+)\]", l)
    if m:
        sec = m.group(1)
    elif "=" in l and not l.startswith("#"):
        chaves.add(f"/{sec}/{l.split('=')[0].strip()}")
travas = [l.strip() for l in open(os.path.join(RAIZ, "desktop/dconf/db/beta.d/locks/00-travas")) if l.strip() and not l.startswith("#")]
confere(travas and all(t in chaves for t in travas), "dconf: toda chave em locks/ tem valor definido em 00-travas")

# XML
for p in arquivos("desktop/xfce/xfconf/*.xml"):
    try:
        ET.parse(p); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None, f"XML valido: {rel(p)}")

# fapolicyd: cada linha util e decisao ou macro
for p in arquivos("desktop/fapolicyd/rules.d/*.rules"):
    ruins = [l for l in open(p) if l.strip() and not l.lstrip().startswith(("#", "%", "allow", "deny", "allow_audit", "deny_audit", "allow_syslog", "deny_syslog", "allow_log", "deny_log"))]
    confere(not ruins, f"fapolicyd: sintaxe basica de {rel(p)}")

# USBGuard
for p in arquivos("desktop/usbguard/*/*.conf") + arquivos("desktop/usbguard/*/*/*.conf"):
    ruins = [l for l in open(p) if l.strip() and not l.lstrip().startswith(("#", "allow ", "block ", "reject "))]
    confere(not ruins, f"USBGuard: sintaxe basica de {rel(p)}")

# polkit: JavaScript valido (so se houver node)
node = shutil.which("node")
for p in arquivos("desktop/polkit/**/*.rules"):
    if node:
        js = os.path.join(tempfile.mkdtemp(), "regra.js")  # node so confere arquivo .js
        shutil.copy(p, js)
        r = subprocess.run([node, "--check", js], capture_output=True, text=True)
        shutil.rmtree(os.path.dirname(js), ignore_errors=True)
        confere(r.returncode == 0, f"polkit: JavaScript valido: {rel(p)}")
    else:
        print(f"PULOU polkit: sem node, {rel(p)} nao conferido")

# scripts
for p in [os.path.join(RAIZ, "instalar.sh"), os.path.join(RAIZ, "testes/test_sistema.sh"), os.path.join(RAIZ, "chromium/empacotar-tema.sh")]:
    r = subprocess.run(["bash", "-n", p], capture_output=True, text=True)
    confere(r.returncode == 0, f"bash -n {rel(p)}")

# render.py: determinismo e unicidade, por edicao
render = os.path.join(RAIZ, "chromium/render.py")
env = os.path.join(RAIZ, "chromium/exemplo.env")
tmp = tempfile.mkdtemp()
try:
    for ed in ("lite", "comum", "escolar"):
        saidas = []
        for n in (1, 2):
            s = os.path.join(tmp, f"{ed}{n}")
            r = subprocess.run([sys.executable, render, "--edicao", ed, "--vars", env, "--saida", s], capture_output=True, text=True)
            confere(r.returncode == 0, f"render.py [{ed}] execucao {n}" + ("" if r.returncode == 0 else f": {r.stderr.strip()[:200]}"))
            saidas.append(s)
        if not all(os.path.isdir(s) for s in saidas):
            continue
        # CA3 estacao/navegador-gerenciado (mesmos bytes; sem politica repetida entre arquivos)
        cmp = filecmp.dircmp(*saidas)
        iguais = not (cmp.left_only or cmp.right_only or cmp.diff_files)
        for sub in cmp.subdirs.values():
            iguais = iguais and not (sub.left_only or sub.right_only or sub.diff_files)
        confere(iguais, f"render.py [{ed}] mesma entrada, mesmos bytes (CA3)")
        vistas = {}
        for p in sorted(glob.glob(os.path.join(saidas[0], "managed", "*.json"))):
            for k in json.load(open(p)):
                vistas.setdefault(k, []).append(os.path.basename(p))
        dup = {k: v for k, v in vistas.items() if len(v) > 1}
        confere(not dup, f"render.py [{ed}] nenhuma politica em mais de um arquivo (R4)" + (f": {dup}" if dup else ""))
        origem = json.load(open(os.path.join(saidas[0], "navegador.origem.json")))["politicas"]
        confere(set(origem) == set(vistas), f"render.py [{ed}] navegador.origem.json lista todas as chaves (R15)")
        dns = [json.load(open(p)).get("DnsOverHttpsMode") for p in glob.glob(os.path.join(saidas[0], "managed", "*.json"))]
        confere([v for v in dns if v is not None] == ["off"], f"render.py [{ed}] DnsOverHttpsMode = off (R9)")

    # instalar.sh numa raiz temporaria: modos (R16)
    for ed in ("lite", "comum", "escolar"):
        d = os.path.join(tmp, "raiz-" + ed)
        r = subprocess.run(["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", ed, "--destino", d], capture_output=True, text=True)
        if r.returncode != 0:
            confere(False, f"instalar.sh [{ed}]: {(r.stderr or r.stdout).strip()[:200]}")
            continue
        confere(True, f"instalar.sh [{ed}] instala em raiz temporaria")
        ruins = []
        for p in glob.glob(os.path.join(d, "etc/chromium/**/*"), recursive=True) + [os.path.join(d, "etc/estacao-beta/navegador.origem.json")]:
            m = stat.S_IMODE(os.stat(p).st_mode)
            if os.path.isfile(p) and m != 0o644:
                ruins.append((os.path.relpath(p, d), oct(m)))
        confere(not ruins, f"instalar.sh [{ed}] arquivos de politica do navegador em 0644 (R16)" + (f": {ruins}" if ruins else ""))
        confere(os.path.isfile(os.path.join(d, "etc/usbguard/rules.d/00-rejeita-compostos.conf")), f"instalar.sh [{ed}] instala regras do USBGuard")
        escolar = os.path.isfile(os.path.join(d, "etc/polkit-1/rules.d/50-beta-escolar.rules"))
        confere(escolar == (ed == "escolar"), f"instalar.sh [{ed}] regra polkit da Escolar so na Escolar")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print(f"\nResumo estatico: {len(falhas)} falha(s)")
sys.exit(1 if falhas else 0)
