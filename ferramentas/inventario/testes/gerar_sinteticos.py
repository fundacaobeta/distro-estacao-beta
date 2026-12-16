#!/usr/bin/env python3
"""Gera inventarios SINTETICOS (beta.inventario/v1) para testar consolidar e sortear.

NAO sao dados de Betim. A distribuicao e uma hipotese plausivel, montada a partir
da #36 (compras publicas 2015-2026): RAM por ano de compra (<=4 / 5-8 / >8 GB),
armazenamento (HDD ate 2019, SSD a partir de 2020) e nivel de CPU inferido pelo
ano. O ano de compra de cada maquina e sorteado de um perfil de parque; as
proporcoes finais mudam com --perfil. Serve para exercitar o codigo, nunca para
afirmar o parque real.

Uso:
    python3 gerar_sinteticos.py --saida DIR [--n 7000] [--semente 20261215] [--perfil misto]
"""
import argparse
import hashlib
import json
import os
import random

# RAM por ano de compra: (<=4, 5-8, >8) em %. Ancoras da #36 (2015, 2018, 2020, 2024, 2026);
# os demais anos sao interpolados linearmente.
ANCORAS_RAM = {
    2012: (92, 7, 1), 2015: (86, 11, 3), 2018: (17, 64, 19), 2020: (13, 21, 67),
    2024: (9, 2, 89), 2026: (26, 6, 69),
}
# fracao de maquinas "so HDD" por ano (#36: 94-98% em 2015-17, 64% em 2019, 55% so SSD em 2020,
# 82-88% so SSD em 2024-26).
HDD_POR_ANO = {2012: 0.98, 2015: 0.96, 2017: 0.94, 2019: 0.64, 2020: 0.30, 2022: 0.22,
               2024: 0.15, 2026: 0.12}

# Obs.: Pentium, Celeron e Atom de varias geracoes nao tem AVX, entao ficam em v2 mesmo em maquinas recentes.
# perfis: peso por ano de compra
PERFIS = {
    "misto": {2011: 1, 2012: 2, 2013: 3, 2014: 4, 2015: 6, 2016: 7, 2017: 8, 2018: 9, 2019: 8,
              2020: 7, 2021: 7, 2022: 8, 2023: 8, 2024: 9, 2025: 9, 2026: 4},
    "antigo": {2009: 6, 2010: 8, 2011: 10, 2012: 12, 2013: 10, 2014: 8, 2015: 8, 2016: 6, 2017: 6,
               2018: 6, 2019: 5, 2020: 4, 2021: 3, 2022: 3, 2023: 3, 2024: 2},
    "novo": {2020: 5, 2021: 8, 2022: 12, 2023: 14, 2024: 18, 2025: 18, 2026: 10, 2019: 3, 2018: 2},
}

FABRICANTES = [
    ("Positivo Tecnologia SA", ["Master N844", "Master N644", "Master D3400", "Union C4200"], 24),
    ("LENOVO", ["ThinkCentre M75q-1", "ThinkCentre M720s", "ThinkPad E14", "V14 G2"], 22),
    ("Dell Inc.", ["OptiPlex 3080", "OptiPlex 7010", "Latitude 3420", "Vostro 3470"], 20),
    ("HP", ["ProDesk 400 G7", "ProDesk 600 G1", "EliteDesk 800 G2", "250 G8"], 14),
    ("Daten Tecnologia", ["DC1-I3", "DT-G4", "DN-I5"], 8),
    ("Acer", ["Veriton X2640G", "Aspire A315", "TravelMate P214"], 7),
    ("Samsung Electronics", ["XE310XDA", "XE340XDA"], 3),
    ("To Be Filled By O.E.M.", ["Montado"], 2),
]
CPUS = {
    # nivel -> [(modelo, fabricante, nucleos)]
    0: [("Intel(R) Pentium(R) 4 CPU 3.00GHz", "GenuineIntel", 1)],
    1: [("Intel(R) Core(TM)2 Duo CPU E7500 @ 2.93GHz", "GenuineIntel", 2),
        ("Intel(R) Pentium(R) CPU E5700 @ 3.00GHz", "GenuineIntel", 2),
        ("AMD Athlon(tm) II X2 250 Processor", "AuthenticAMD", 2)],
    2: [("Intel(R) Core(TM) i3-2120 CPU @ 3.30GHz", "GenuineIntel", 2),
        ("Intel(R) Core(TM) i5-3470 CPU @ 3.20GHz", "GenuineIntel", 4),
        ("Intel(R) Celeron(R) CPU J1900 @ 1.99GHz", "GenuineIntel", 4),
        ("AMD A8-5600K APU", "AuthenticAMD", 4)],
    3: [("Intel(R) Core(TM) i5-4590 CPU @ 3.30GHz", "GenuineIntel", 4),
        ("Intel(R) Core(TM) i3-8100 CPU @ 3.60GHz", "GenuineIntel", 4),
        ("Intel(R) Core(TM) i5-10400 CPU @ 2.90GHz", "GenuineIntel", 6),
        ("11th Gen Intel(R) Core(TM) i5-1135G7 @ 2.40GHz", "GenuineIntel", 4),
        ("AMD Ryzen 5 3500U with Radeon Vega Mobile Gfx", "AuthenticAMD", 4)],
    4: [("12th Gen Intel(R) Core(TM) i7-12700 (AVX-512 habilitado)", "GenuineIntel", 12)],
}
IMPRESSORAS = [
    ("HP LaserJet Pro M404dn", "HP Universal Printing PCL 6", "IP"),
    ("HP LaserJet P1102w", "HP LaserJet Professional P1102w", "USB001"),
    ("Brother HL-L2360DW", "Brother HL-L2360D series", "IP"),
    ("Epson L3150", "EPSON L3150 Series", "USB001"),
    ("Samsung M2020", "Samsung M2020 Series", "WSD"),
    ("Lexmark MS321dn", "Lexmark Universal v2", "IP"),
    ("Ricoh MP 301", "RICOH PCL6 Driver for Universal Print", "IP"),
]
WIN_VERSOES = [
    ("Microsoft Windows 10 Pro", "10.0.19045", "22H2", "19045"),
    ("Microsoft Windows 10 Pro", "10.0.19044", "21H2", "19044"),
    ("Microsoft Windows 11 Pro", "10.0.22631", "23H2", "22631"),
    ("Microsoft Windows 7 Professional", "6.1.7601", None, "7601"),
]


def _interp(tabela, ano):
    anos = sorted(tabela)
    if ano <= anos[0]:
        return tabela[anos[0]]
    if ano >= anos[-1]:
        return tabela[anos[-1]]
    for a, b in zip(anos, anos[1:]):
        if a <= ano <= b:
            t = (ano - a) / float(b - a)
            va, vb = tabela[a], tabela[b]
            if isinstance(va, tuple):
                return tuple(x + (y - x) * t for x, y in zip(va, vb))
            return va + (vb - va) * t


def _escolha(rng, pares):
    total = sum(p for _, p in pares)
    x = rng.random() * total
    for item, peso in pares:
        x -= peso
        if x <= 0:
            return item
    return pares[-1][0]


def _nivel_por_ano(rng, ano):
    if ano <= 2010:
        return _escolha(rng, [(0, 6), (1, 74), (2, 20)])
    if ano <= 2012:
        return _escolha(rng, [(1, 25), (2, 75)])
    if ano <= 2014:
        return _escolha(rng, [(1, 6), (2, 54), (3, 40)])
    if ano <= 2017:
        return _escolha(rng, [(1, 2), (2, 38), (3, 60)])
    if ano <= 2023:
        return _escolha(rng, [(2, 25), (3, 75)])
    return _escolha(rng, [(2, 22), (3, 75), (4, 3)])


def _mac(rng):
    return ":".join("%02x" % rng.randrange(256) for _ in range(6))


def _flags(nivel):
    return {"v1": nivel >= 1, "v2": nivel >= 2, "v3": nivel >= 3, "v4": nivel >= 4}


def gerar_maquina(rng, indice, perfil="misto", pesos_ano=None):
    pesos = pesos_ano or PERFIS[perfil]
    ano = _escolha(rng, sorted(pesos.items()))
    r1, r2, r3 = _interp(ANCORAS_RAM, ano)
    classe = _escolha(rng, [("p", r1), ("m", r2), ("g", r3)])
    if classe == "p":
        ram_nominal = _escolha(rng, [(1, 3), (2, 40), (3, 4), (4, 53)])
    elif classe == "m":
        ram_nominal = _escolha(rng, [(6, 10), (8, 90)])
    else:
        ram_nominal = _escolha(rng, [(12, 6), (16, 74), (32, 20)])
    # a RAM medida fica abaixo do nominal (video integrado e firmware reservam parte)
    reserva = rng.uniform(0.02, 0.12) if ram_nominal >= 3 else rng.uniform(0.04, 0.12)
    ram_mb = int(ram_nominal * 1024 * (1 - reserva))

    nivel = _nivel_por_ano(rng, ano)
    cpu = rng.choice(CPUS[nivel])
    hdd_prob = _interp(HDD_POR_ANO, ano)
    so_linux = rng.random() < 0.03
    nome_disco = rng.random()
    discos = []
    tam = rng.choice([120, 128, 240, 256, 480, 512, 1000])
    if rng.random() < hdd_prob:
        discos.append({"tipo": "HDD", "barramento": "sata", "tamanho_gb": rng.choice([250, 320, 500, 1000])})
    else:
        bar = "nvme" if ano >= 2019 and rng.random() < 0.55 else "sata"
        discos.append({"tipo": "SSD", "barramento": bar, "tamanho_gb": tam})
        if rng.random() < 0.08:
            discos.append({"tipo": "HDD", "barramento": "sata", "tamanho_gb": 1000})
    if nome_disco < 0.01:
        discos = [{"tipo": "desconhecido", "barramento": "desconhecido", "tamanho_gb": 500}]

    uefi = ano >= 2013 and rng.random() < (0.55 if ano < 2016 else 0.97)
    sb = (rng.random() < 0.7) if uefi else None
    tpm_p = ano >= 2016 and rng.random() < 0.88
    tpm_v = ("2.0" if rng.random() < 0.9 else "1.2") if tpm_p else None
    if ano <= 2013 and rng.random() < 0.1:
        tpm_p, tpm_v = True, "1.2"

    fab, modelos, _ = _escolha(rng, [((f, m, p), p) for f, m, p in FABRICANTES])
    modelo = rng.choice(modelos) if isinstance(modelos, list) else modelos
    serial = "SN%s%07d" % (hashlib.sha256(b"%d" % indice).hexdigest()[:4].upper(), indice)
    if fab.startswith("To Be"):
        fab, serial = None, None
    gpu_cls = _escolha(rng, [("intel", 80), ("amd", 10), ("nvidia", 10)]) if ram_nominal >= 6 else "intel"
    gpu_modelo = {"intel": "Intel(R) UHD Graphics 630" if ano >= 2018 else "Intel(R) HD Graphics 4000",
                  "amd": "AMD Radeon(TM) Graphics", "nvidia": "NVIDIA GeForce GT 710"}[gpu_cls]
    gpu_fab = {"intel": "Intel Corporation", "amd": "Advanced Micro Devices, Inc.", "nvidia": "NVIDIA"}[gpu_cls]
    gpu = {"fabricante": gpu_fab, "modelo": gpu_modelo, "driver": None,
           "driver_versao": "%d.%d.%d.%d" % (rng.choice([27, 30, 31]), rng.randint(0, 20), rng.randint(0, 9999), rng.randint(0, 9999))}

    n_impr = _escolha(rng, [(0, 25), (1, 55), (2, 15), (3, 5)])
    impr = []
    for _ in range(n_impr):
        n, d, p = rng.choice(IMPRESSORAS)
        impr.append({"nome": n, "driver": d, "porta": p, "virtual": False})
    impr.append({"nome": "Microsoft Print to PDF", "driver": "Microsoft Print To PDF", "porta": "PORTPROMPT:", "virtual": True})

    rede = [{"tipo": "ethernet", "mac": _mac(rng)}]
    if rng.random() < 0.3:
        rede.append({"tipo": "wifi", "mac": _mac(rng)})

    if so_linux:
        so = {"familia": "linux", "nome": "Ubuntu 22.04.4 LTS", "versao": "22.04", "build": "6.5.0-35-generic", "arquitetura": "x86_64"}
        coletor = {"nome": "coletar.sh", "versao": "1.0.0", "plataforma": "linux", "executou_como_admin": False}
        metodo = "ld.so"
    else:
        nome_so, ver, exibida, build = _escolha(rng, [(WIN_VERSOES[0], 62), (WIN_VERSOES[1], 8), (WIN_VERSOES[2], 28), (WIN_VERSOES[3], 2)])
        so = {"familia": "windows", "nome": nome_so, "versao": ver, "versao_exibida": exibida, "build": build, "arquitetura": "x86_64" if nivel else "x86"}
        coletor = {"nome": "coletar.ps1", "versao": "1.0.0", "plataforma": "windows", "executou_como_admin": False}
        metodo = "IsProcessorFeaturePresent"
    avisos = []
    if serial is None:
        avisos.append("serial_indisponivel")
    if so_linux and serial is None:
        avisos.append("serial_indisponivel_sem_root")

    origem_txt = serial or ("sintetico-%d" % indice)
    dia = rng.randint(1, 28)
    mes = rng.choice([1, 2, 3])
    return {
        "esquema": "beta.inventario/v1",
        "id_maquina": hashlib.sha256(origem_txt.lower().encode()).hexdigest()[:16],
        "id_origem": "serial" if serial else "uuid",
        "coletado_em": "2027-%02d-%02dT%02d:%02d:00Z" % (mes, dia, rng.randint(7, 18), rng.randint(0, 59)),
        "coletor": coletor,
        "fabricante": fab,
        "modelo": modelo,
        "serial": serial,
        "cpu": {"modelo": cpu[0], "fabricante": cpu[1], "nucleos_fisicos": cpu[2],
                "nucleos_logicos": cpu[2] * (2 if nivel >= 3 and rng.random() < 0.4 else 1),
                "arquitetura": "x86_64" if nivel else "x86", "cpu_64bits": nivel >= 1,
                "nivel_x86_64": nivel, "nivel_metodo": metodo, "flags_nivel": _flags(nivel)},
        "ram_mb": ram_mb,
        "discos": discos,
        "gpus": [gpu],
        "tpm": {"presente": tpm_p, "versao": tpm_v, "metodo": "Win32_PnPEntity" if not so_linux else "/sys/class/tpm"},
        "firmware": "UEFI" if uefi else "BIOS",
        "secure_boot": sb,
        "so": so,
        "impressoras": impr,
        "rede": rede,
        "avisos": avisos,
        "_ano_compra": ano,   # removido antes de gravar; so para testes de distribuicao
    }


def gerar(n=7000, semente=20261215, perfil="misto", pesos_ano=None):
    rng = random.Random(semente)
    vistos = set()
    saida = []
    i = 0
    while len(saida) < n:
        i += 1
        m = gerar_maquina(rng, i, perfil, pesos_ano)
        if m["id_maquina"] in vistos:
            continue
        vistos.add(m["id_maquina"])
        saida.append(m)
    return saida


def gravar(maquinas, diretorio):
    os.makedirs(diretorio, exist_ok=True)
    for m in maquinas:
        m = {k: v for k, v in m.items() if not k.startswith("_")}
        with open(os.path.join(diretorio, m["id_maquina"] + ".json"), "w", encoding="utf-8") as f:
            json.dump(m, f, ensure_ascii=False)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--saida", required=True)
    ap.add_argument("--n", type=int, default=7000)
    ap.add_argument("--semente", type=int, default=20261215)
    ap.add_argument("--perfil", choices=sorted(PERFIS), default="misto")
    a = ap.parse_args(argv)
    ms = gerar(a.n, a.semente, a.perfil)
    gravar(ms, a.saida)
    print("%d maquinas sinteticas em %s (semente %d, perfil %s)" % (len(ms), a.saida, a.semente, a.perfil))


if __name__ == "__main__":
    main()
