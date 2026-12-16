"""Hardware da maquina para a decisao.

Reaproveita ferramentas/inventario/beta_inv.py (nivel x86-64, RAM nominal com tolerancia
0,85, classe de GPU, tipo de disco) e o formato beta.inventario/v1 do coletar.sh.
Entrada da decisao = "sonda" (beta.sonda/v1): o inventario mais extras que o inventario
ainda nao coleta (OpenGL por hardware, USB/PCI, monitores). Um inventario puro tambem vale.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

from .erros import ErroDecisao

RAIZ = Path(__file__).resolve().parents[4]
DIR_INVENTARIO = RAIZ / "ferramentas" / "inventario"
if str(DIR_INVENTARIO) not in sys.path:
    sys.path.insert(0, str(DIR_INVENTARIO))
import beta_inv  # noqa: E402  (depende do sys.path acima)

ESQUEMA_SONDA = "beta.sonda/v1"

# Tipo de GPU: "dedicada", "integrada" ou "desconhecida" (sem GPU: "nenhuma").
# O inventario nao traz a classe PCI nem a memoria dedicada, so fabricante e modelo; por isso o
# fabricante sozinho NAO basta (uma APU AMD e "AMD"). Regras por modelo, so o que e certo:
#   - o campo opcional gpu["tipo"] ("dedicada"|"integrada"), quando o coletor o preencher, vale primeiro;
#   - NVIDIA (GeForce, Quadro, RTX, Tesla) e dedicada; Intel HD/UHD/Iris/Graphics e integrada;
#   - AMD e dedicada so com modelo de placa (Radeon RX, Pro W/WX, R9/R7/R5 2xx-3xx) e integrada com
#     modelo de APU (Vega N, "NNNM", "Radeon Graphics"); a checagem de APU vem antes ("RX Vega 11" e APU);
#   - qualquer outro caso (Intel Arc, AMD sem modelo, "pci 1002:xxxx") e "desconhecida": a regra pede
#     confirmacao da TI em vez de chutar.
_DEDICADA = (
    re.compile(r"\b(geforce|quadro|rtx|gtx|tesla|titan)\b"),
    re.compile(r"\bradeon\s+(rx|pro\s+(w|wx|vii|duo)|r[579]\s+[23]\d\d[a-z]*\b|vii\b|fury|nano)"),
)
_INTEGRADA = (
    re.compile(r"\b(hd|uhd|iris|iris xe|xe)\s*graphics\b"),
    re.compile(r"\biris\b"),
    re.compile(r"\bradeon\s+(vega\s*\d+|\d{3}m|graphics|r[2-7]\s+graphics)\b"),
    re.compile(r"\bvega\s*\d+\b"),
)


def _tipo_de_gpu(g):
    explicito = (g.get("tipo") or "").lower()
    if explicito in ("dedicada", "integrada"):
        return explicito
    texto = ("%s %s" % (g.get("fabricante") or "", g.get("modelo") or "")).lower()
    if any(r.search(texto) for r in _INTEGRADA):
        return "integrada"
    if any(r.search(texto) for r in _DEDICADA):
        return "dedicada"
    return "desconhecida"


def gpu_tipo(gpus):
    """Resume as GPUs: dedicada se alguma for; senao desconhecida se alguma for; senao integrada."""
    if not gpus:
        return "nenhuma"
    tipos = {_tipo_de_gpu(g) for g in gpus}
    for t in ("dedicada", "desconhecida", "integrada"):
        if t in tipos:
            return t
    return "desconhecida"


def carregar_sonda(caminho):
    with open(caminho, encoding="utf-8") as f:
        return json.load(f)


def separar(sonda):
    """Devolve (inventario, extras) de uma sonda ou de um inventario puro."""
    if sonda.get("esquema") == ESQUEMA_SONDA:
        return sonda["inventario"], sonda.get("extras") or {}
    if sonda.get("esquema") == beta_inv.ESQUEMA:
        return sonda, {}
    raise ErroDecisao("entrada de hardware desconhecida (esquema %r)" % sonda.get("esquema"), "hardware_invalido")


def resumir(sonda):
    """Resumo normalizado e estavel do hardware (e o que entra no manifesto)."""
    inv, extras = separar(sonda)
    a = beta_inv.atributos(inv, beta_inv.carregar_regras())
    gpus = inv.get("gpus") or []
    gl = extras.get("gl_por_hardware")
    return {
        "id_maquina": inv["id_maquina"],
        "serial": inv.get("serial"),
        "ram_nominal_gb": a["ram_nominal_gb"],
        "cpu_nivel": a["cpu_nivel"],
        "gpu_classe": a["gpu_classe"],
        "gpu_tipo": gpu_tipo(gpus),
        "n_gpus": len(gpus),
        "gl_por_hardware": gl,
        "disco_tipo": a["disco_tipo"],
        "disco_total_gb": a["disco_total_gb"],
        "firmware": a["firmware"],
        "tpm": a["tpm"],
        "secure_boot": a["secure_boot"],
        "perifericos": list(extras.get("perifericos") or []),
        "monitores": extras.get("monitores_conectados"),
    }


def modulos_detectados(resumo, regras):
    """Modulos sugeridos pelos perifericos. Sao SUGESTAO: a TI confirma."""
    achados = set()
    for p in resumo["perifericos"]:
        for r in regras["perifericos"]:
            c = r["casa"]
            if "usb_classe" in c and p.get("barramento") == "usb" and c["usb_classe"] in (p.get("classes") or []):
                achados.add(r["modulo"])
            if "usb_vid" in c and p.get("barramento") == "usb" and p.get("vid") == c["usb_vid"]:
                achados.add(r["modulo"])
    if (resumo["monitores"] or 0) >= regras["monitores_multimonitor"]:
        achados.add("multimonitor")
    return sorted(achados)


# ---------------------------------------------------------------- sondagem local [humano: Linux real]

def extras_usb(raiz_sys="/sys"):
    """Lista dispositivos USB por /sys/bus/usb/devices (vid, pid e classes das interfaces)."""
    base = Path(raiz_sys) / "bus" / "usb" / "devices"
    saida = {}
    if not base.is_dir():
        return []
    for d in sorted(base.iterdir()):
        nome = d.name
        if ":" in nome:  # interface "1-2:1.0": soma a classe ao dispositivo pai
            pai = nome.split(":")[0]
            try:
                classe = (d / "bInterfaceClass").read_text().strip()
            except OSError:
                continue
            saida.setdefault(pai, {"barramento": "usb", "classes": []})["classes"].append(classe)
            continue
        try:
            vid = (d / "idVendor").read_text().strip()
            pid = (d / "idProduct").read_text().strip()
        except OSError:
            continue
        item = saida.setdefault(nome, {"barramento": "usb", "classes": []})
        item.update({"vid": vid, "pid": pid})
    return [v for v in saida.values() if "vid" in v]


def gl_por_hardware():
    """True/False pelo renderer do glxinfo; None se nao deu para testar."""
    try:
        txt = subprocess.run(["glxinfo", "-B"], capture_output=True, text=True, timeout=20).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    for linha in txt.splitlines():
        if "OpenGL renderer string" in linha:
            r = linha.lower()
            return not any(s in r for s in ("llvmpipe", "softpipe", "swrast"))
    return None


def sondar_local():
    """Roda o coletar.sh do inventario e junta os extras. Exige Linux."""
    out = subprocess.run(["bash", str(DIR_INVENTARIO / "coletar.sh"), "--stdout"], capture_output=True, text=True, check=True).stdout
    inv = json.loads(out)
    return {"esquema": ESQUEMA_SONDA, "inventario": inv,
            "extras": {"gl_por_hardware": gl_por_hardware(), "perifericos": extras_usb(), "monitores_conectados": None}}
