#!/usr/bin/env python3
"""Regenera os exemplos desta pasta (sonda sintetica e manifesto). Use da raiz do repositorio:
    .venv/bin/python estacao/instalador/decisao/exemplos/gerar.py
Os testes conferem que os arquivos versionados continuam iguais ao que isto gera."""
import json
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent / "testes"))
import _comum as C  # noqa: E402
from beta_decisao import hardware, precadastro  # noqa: E402

SONDA = lambda: C.S.maquina(serial="EXEMPLO-EDU-0001", ram_mb=1900, nivel=2, gl=True)  # noqa: E731


SONDA_CAD = lambda: C.S.maquina(serial="EXEMPLO-CAD-0001", ram_mb=15800, nivel=3, gpus=(C.S.GPU_NVIDIA,), gl=True)  # noqa: E731


def gerar():
    sonda = SONDA()
    tab = precadastro.carregar(AQUI / "precadastro.csv", None, C.REGRAS["seriais_invalidos"])
    e = precadastro.buscar(tab, "EXEMPLO-EDU-0001", C.REGRAS["seriais_invalidos"])
    m = C.planejar(sonda, e["perfil"], base="fedora-bootc", modulos_extra=e["modulos_extra"])
    fmt = lambda o: json.dumps(o, indent=2, sort_keys=True, ensure_ascii=False) + "\n"  # noqa: E731
    cad = SONDA_CAD()
    mw = C.planejar(cad, "engenharia-cad", base="fedora-bootc")
    return {"sonda-escola-2gb.json": fmt(sonda), "manifesto-exemplo.json": fmt(m),
            "sonda-cad-16gb.json": fmt(cad), "manifesto-workstation.json": fmt(mw)}


if __name__ == "__main__":
    for nome, texto in gerar().items():
        (AQUI / nome).write_text(texto, encoding="utf-8")
        print("gravado", nome)
