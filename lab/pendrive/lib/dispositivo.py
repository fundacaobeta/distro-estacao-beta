#!/usr/bin/env python3
"""Fatos e travas de seguranca sobre um dispositivo de bloco (macOS e Linux).

Uso:
  dispositivo.py info DISPOSITIVO                    # JSON com os fatos normalizados
  dispositivo.py resumo DISPOSITIVO                  # texto para a pessoa conferir
  dispositivo.py avaliar DISPOSITIVO --minimo BYTES [--maximo BYTES]
                                                     # JSON {"dispositivo":..., "recusas":[...]}; sai com 3 se houver recusa
DISPOSITIVO pode ser "fixture:ARQUIVO.json" (so para teste: devolve os fatos do arquivo e nunca
vira alvo de gravacao; o gravador recusa fixture com --executar).

So le informacao (diskutil, lsblk, findmnt). Nao grava nada.
"""
import json
import os
import plistlib
import re
import subprocess
import sys

MONTAGENS_DO_SISTEMA = ("/", "/boot", "/boot/efi", "/efi", "/usr", "/var", "/home", "/etc", "/opt", "/System", "/Users", "/Library", "/private", "[SWAP]")
TAMANHO_SETOR = 512


def rodar(*args):
    r = subprocess.run(list(args), capture_output=True)
    return r.returncode, r.stdout, r.stderr.decode("utf-8", "replace")


def e_sistema(montagens):
    for m in montagens:
        if m in MONTAGENS_DO_SISTEMA or m.startswith("/System") or m.startswith("/boot") or m.startswith("/private"):
            return True
    return False


def info_macos(dev):
    if not re.fullmatch(r"/dev/r?disk[0-9]+", dev):
        raise SystemExit("identificador invalido no macOS (esperado /dev/diskN): " + dev)
    dev = dev.replace("/dev/rdisk", "/dev/disk")
    rc, out, err = rodar("diskutil", "info", "-plist", dev)
    if rc != 0:
        raise SystemExit("diskutil nao conhece " + dev + ": " + err.strip())
    p = plistlib.loads(out)
    d = {
        "caminho": dev,
        "sistema_operacional": "macos",
        "disco_inteiro": bool(p.get("WholeDisk")),
        "marca": (p.get("IORegistryEntryName") or "").strip(),
        "modelo": (p.get("MediaName") or "").strip(),
        "tamanho_bytes": int(p.get("TotalSize") or p.get("Size") or 0),
        "setor_logico": int(p.get("DeviceBlockSize") or 0),
        "barramento": (p.get("BusProtocol") or "").lower(),
        "usb": (p.get("BusProtocol") or "").upper() == "USB",
        "interno": bool(p.get("Internal")),
        "removivel": bool(p.get("RemovableMediaOrExternalDevice")) or bool(p.get("RemovableMedia")),
        "virtual": (p.get("VirtualOrPhysical") or "") == "Virtual" or bool(p.get("VirtualOrPhysical") is None and p.get("BusProtocol") in ("Disk Image",)),
        "somente_leitura": not bool(p.get("WritableMedia", True)),
        "particoes": [],
        "montagens": [],
    }
    # Particoes e volumes (inclui volumes APFS) com seus pontos de montagem.
    rc, out, _ = rodar("diskutil", "list", "-plist", dev)
    if rc == 0:
        for disco in plistlib.loads(out).get("AllDisksAndPartitions", []):
            if disco.get("DeviceIdentifier") != dev.replace("/dev/", ""):
                continue
            for part in disco.get("Partitions", []) + disco.get("APFSVolumes", []):
                mp = part.get("MountPoint") or ""
                d["particoes"].append({"caminho": "/dev/" + part.get("DeviceIdentifier", "?"), "tamanho_bytes": int(part.get("Size") or part.get("CapacityInUse") or 0),
                                       "rotulo": part.get("VolumeName") or "", "tipo": part.get("Content") or "", "montagem": mp})
                if mp:
                    d["montagens"].append(mp)
    # O disco do sistema: o dono de "/" e, no APFS, os discos fisicos que sustentam o contêiner sintetizado.
    donos = set()
    for ponto in ("/", "/System/Volumes/Data"):
        rc, out, _ = rodar("diskutil", "info", "-plist", ponto)
        if rc != 0:
            continue
        q = plistlib.loads(out)
        if q.get("ParentWholeDisk"):
            donos.add(q["ParentWholeDisk"])
        for loja in q.get("APFSPhysicalStores", []) or []:
            ident = loja.get("APFSPhysicalStore") or ""
            m = re.match(r"(disk[0-9]+)", ident)
            if m:
                donos.add(m.group(1))
    d["donos_do_sistema"] = sorted(donos)
    d["sistema"] = dev.replace("/dev/", "") in donos or e_sistema(d["montagens"])
    return d


def info_linux(dev):
    if not re.fullmatch(r"/dev/[A-Za-z0-9/_-]+", dev):
        raise SystemExit("identificador invalido: " + dev)
    cols = "NAME,PATH,TYPE,SIZE,RM,HOTPLUG,TRAN,VENDOR,MODEL,RO,LOG-SEC,LABEL,FSTYPE,MOUNTPOINTS"
    rc, out, err = rodar("lsblk", "-b", "-J", "-o", cols, dev)
    if rc != 0:  # lsblk antigo sem MOUNTPOINTS
        rc, out, err = rodar("lsblk", "-b", "-J", "-o", cols.replace("MOUNTPOINTS", "MOUNTPOINT"), dev)
    if rc != 0:
        raise SystemExit("lsblk nao conhece " + dev + ": " + err.strip())
    no = json.loads(out)["blockdevices"][0]

    def truthy(v):
        return v in (True, 1, "1", "true")

    d = {
        "caminho": dev,
        "sistema_operacional": "linux",
        "disco_inteiro": no.get("type") == "disk",
        "marca": (no.get("vendor") or "").strip(),
        "modelo": (no.get("model") or "").strip(),
        "tamanho_bytes": int(no.get("size") or 0),
        "setor_logico": int(no.get("log-sec") or 0),
        "barramento": (no.get("tran") or "").lower(),
        "usb": (no.get("tran") or "").lower() == "usb",
        "interno": not (truthy(no.get("hotplug")) or truthy(no.get("rm"))),
        "removivel": truthy(no.get("rm")) or truthy(no.get("hotplug")),
        "virtual": no.get("type") in ("loop", "rom") or (no.get("path") or "").startswith("/dev/loop"),
        "somente_leitura": truthy(no.get("ro")),
        "particoes": [],
        "montagens": [],
    }

    def andar(n, raiz):
        mps = n.get("mountpoints") or ([n["mountpoint"]] if n.get("mountpoint") else [])
        mps = [m for m in mps if m]
        if not raiz:
            d["particoes"].append({"caminho": n.get("path") or "/dev/" + n.get("name", "?"), "tamanho_bytes": int(n.get("size") or 0),
                                   "rotulo": n.get("label") or "", "tipo": n.get("fstype") or "", "montagem": ",".join(mps)})
        d["montagens"].extend(mps)
        for f in n.get("children", []) or []:
            andar(f, False)

    andar(no, True)
    d["sistema"] = e_sistema(d["montagens"])
    return d


def info(dev):
    if dev.startswith("fixture:"):
        with open(dev[len("fixture:"):], encoding="utf-8") as f:
            d = json.load(f)
        d.setdefault("caminho", dev)
        d["fixture"] = True
        d.setdefault("montagens", [])
        d.setdefault("particoes", [])
        d.setdefault("setor_logico", TAMANHO_SETOR)
        return d
    if sys.platform == "darwin":
        return info_macos(dev)
    return info_linux(dev)


def avaliar(d, minimo, maximo):
    r = []
    if not d.get("disco_inteiro"):
        r.append("nao e um disco inteiro (use o disco, nao uma particao ou volume)")
    if d.get("sistema"):
        r.append("contem o sistema operacional desta maquina (montado em / ou /System, ou dono de /)")
    if d.get("interno"):
        r.append("e um disco interno")
    if not d.get("usb"):
        r.append("o barramento nao e USB (barramento: %s)" % (d.get("barramento") or "desconhecido"))
    if not d.get("removivel"):
        r.append("nao e removivel nem externo")
    if d.get("virtual"):
        r.append("e um disco virtual (imagem de disco ou loop)")
    if d.get("somente_leitura"):
        r.append("esta protegido contra gravacao")
    if d.get("setor_logico") != TAMANHO_SETOR:
        r.append("setor logico de %s bytes (so 512 e suportado)" % d.get("setor_logico"))
    if e_sistema(d.get("montagens", [])):
        r.append("tem volume montado em caminho do sistema: " + ", ".join(m for m in d["montagens"] if e_sistema([m])))
    t = int(d.get("tamanho_bytes") or 0)
    if t < minimo:
        r.append("pequeno demais: %d bytes (minimo para este perfil: %d)" % (t, minimo))
    if maximo and t > maximo:
        r.append("grande demais para um pendrive: %d bytes (limite %d; use --permitir-disco-grande se for de proposito)" % (t, maximo))
    # remove duplicatas mantendo a ordem
    vistos, saida = set(), []
    for x in r:
        if x not in vistos:
            vistos.add(x)
            saida.append(x)
    return saida


def resumo(d):
    gb = d.get("tamanho_bytes", 0) / 1e9
    linhas = [
        "  Identificador : %s" % d.get("caminho"),
        "  Marca / modelo: %s / %s" % (d.get("marca") or "?", d.get("modelo") or "?"),
        "  Tamanho       : %.1f GB (%d bytes)" % (gb, d.get("tamanho_bytes", 0)),
        "  Barramento    : %s    removivel/externo: %s    interno: %s    virtual: %s" % (
            d.get("barramento") or "?", "sim" if d.get("removivel") else "nao", "sim" if d.get("interno") else "nao", "sim" if d.get("virtual") else "nao"),
        "  Particoes     : %d" % len(d.get("particoes", [])),
    ]
    for p in d.get("particoes", []):
        linhas.append("      %-16s %8.1f GB  %-22s %s %s" % (p.get("caminho"), p.get("tamanho_bytes", 0) / 1e9, p.get("tipo") or "-", p.get("rotulo") or "", ("(montado em %s)" % p["montagem"]) if p.get("montagem") else ""))
    return "\n".join(linhas)


def main(argv):
    if len(argv) >= 3 and argv[1] == "resumo":
        print(resumo(info(argv[2])))
        return 0
    if len(argv) < 3 or argv[1] not in ("info", "avaliar"):
        print(__doc__, file=sys.stderr)
        return 2
    dev = argv[2]
    d = info(dev)
    if argv[1] == "info":
        print(json.dumps(d, ensure_ascii=False, indent=2))
        return 0
    minimo, maximo = 0, 0
    a = argv[3:]
    while a:
        if a[0] == "--minimo":
            minimo = int(a[1]); a = a[2:]
        elif a[0] == "--maximo":
            maximo = int(a[1]); a = a[2:]
        else:
            raise SystemExit("opcao desconhecida: " + a[0])
    recusas = avaliar(d, minimo, maximo)
    print(json.dumps({"dispositivo": d, "recusas": recusas}, ensure_ascii=False))
    return 3 if recusas else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
