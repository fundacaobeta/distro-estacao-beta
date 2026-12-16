#!/usr/bin/env python3
"""Ferramentas de GPO como codigo do kit Windows (so biblioteca padrao do Python).

Formato-fonte: texto "LGPO text" da Microsoft (LGPO.exe /t), versionavel e revisavel.
Cada entrada tem 3 linhas e um separador em branco:

    Computer            (ou User)
    SOFTWARE\\Policies\\Chromium
    DnsOverHttpsMode
    SZ:off

Tipos aceitos: DWORD:n  QWORD:n  SZ:texto  EXSZ:texto  DELETE (apaga o valor).
Linhas que comecam com ponto e virgula sao comentarios.

Subcomandos:
  validar ARQ...                 le e confere os arquivos
  samba-json ARQ...              escreve o JSON de "samba-tool gpo load --content"
  chromium-json JSON [--chave K] converte politicas do Chromium (JSON gerenciado) em LGPO text
"""
import argparse
import json
import re
import sys

TIPOS_REG = {"DWORD": "REG_DWORD", "QWORD": "REG_QWORD", "SZ": "REG_SZ", "EXSZ": "REG_EXPAND_SZ"}


class ErroLgpo(Exception):
    pass


def le_lgpo(texto, origem="<texto>"):
    """Devolve lista de dicts: classe, chave, valor, tipo, dado."""
    entradas = []
    bloco = []
    numeros = []

    def fecha():
        if not bloco:
            return
        if len(bloco) != 4:
            raise ErroLgpo("%s:%d: entrada precisa de 4 linhas (classe, chave, valor, dado)" % (origem, numeros[0]))
        classe, chave, valor, dado = bloco
        if classe not in ("Computer", "User"):
            raise ErroLgpo("%s:%d: classe invalida %r" % (origem, numeros[0], classe))
        if dado == "DELETE":
            tipo, d = "DELETE", None
        else:
            m = re.match(r"^(DWORD|QWORD|SZ|EXSZ):(.*)$", dado)
            if not m:
                raise ErroLgpo("%s:%d: dado invalido %r" % (origem, numeros[0], dado))
            tipo, d = m.group(1), m.group(2)
            if tipo in ("DWORD", "QWORD"):
                if not re.match(r"^\d+$", d):
                    raise ErroLgpo("%s:%d: numero invalido %r" % (origem, numeros[0], d))
                d = int(d)
                if tipo == "DWORD" and d > 0xFFFFFFFF:
                    raise ErroLgpo("%s:%d: DWORD fora da faixa" % (origem, numeros[0]))
        entradas.append({"classe": classe, "chave": chave, "valor": valor, "tipo": tipo, "dado": d})

    for n, linha in enumerate(texto.splitlines(), 1):
        linha = linha.rstrip("\r")
        if linha.startswith(";"):
            continue
        if not linha.strip():
            fecha()
            bloco, numeros = [], []
            continue
        if not bloco:
            numeros = [n]
        bloco.append(linha)
    fecha()
    return entradas


def escreve_lgpo(entradas):
    saida = []
    for e in entradas:
        dado = "DELETE" if e["tipo"] == "DELETE" else "%s:%s" % (e["tipo"], e["dado"])
        saida.append("%s\n%s\n%s\n%s\n" % (e["classe"], e["chave"], e["valor"], dado))
    return "\n".join(saida)


def para_samba(entradas):
    """Formato de 'samba-tool gpo load': keyname, valuename, class, type, data."""
    itens = []
    for e in entradas:
        if e["tipo"] == "DELETE":
            continue  # remocao usa 'samba-tool gpo remove'; nao entra no load
        itens.append({
            "keyname": e["chave"],
            "valuename": e["valor"],
            "class": "MACHINE" if e["classe"] == "Computer" else "USER",
            "type": TIPOS_REG[e["tipo"]],
            "data": e["dado"],
        })
    return itens


def de_chromium(politicas, chave_base):
    """Politicas gerenciadas do Chromium (dict nome->valor) em entradas LGPO (Computer)."""
    entradas = []
    for nome in sorted(politicas):
        v = politicas[nome]
        if isinstance(v, bool):
            entradas.append(dict(classe="Computer", chave=chave_base, valor=nome, tipo="DWORD", dado=int(v)))
        elif isinstance(v, int):
            entradas.append(dict(classe="Computer", chave=chave_base, valor=nome, tipo="DWORD", dado=v))
        elif isinstance(v, str):
            entradas.append(dict(classe="Computer", chave=chave_base, valor=nome, tipo="SZ", dado=v))
        elif isinstance(v, list) and all(isinstance(i, str) for i in v):
            sub = chave_base + "\\" + nome
            for i, item in enumerate(v, 1):
                entradas.append(dict(classe="Computer", chave=sub, valor=str(i), tipo="SZ", dado=item))
        else:
            # dict e lista de dict: o Chromium le como texto JSON no registro
            entradas.append(dict(classe="Computer", chave=chave_base, valor=nome, tipo="SZ",
                                 dado=json.dumps(v, ensure_ascii=False, sort_keys=True, separators=(",", ":"))))
    return entradas


def _le(caminho):
    with open(caminho, encoding="utf-8") as f:
        return le_lgpo(f.read(), caminho)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("validar"); p.add_argument("arquivos", nargs="+")
    p = sub.add_parser("samba-json"); p.add_argument("arquivos", nargs="+")
    p = sub.add_parser("chromium-json"); p.add_argument("json")
    p.add_argument("--chave", default="SOFTWARE\\Policies\\Chromium",
                   help="chave do navegador: SOFTWARE\\Policies\\Chromium, SOFTWARE\\Policies\\Google\\Chrome ou SOFTWARE\\Policies\\Microsoft\\Edge")
    a = ap.parse_args(argv)
    try:
        if a.cmd == "validar":
            for arq in a.arquivos:
                print("%s: %d entradas" % (arq, len(_le(arq))))
        elif a.cmd == "samba-json":
            todas = []
            for arq in a.arquivos:
                todas += _le(arq)
            print(json.dumps(para_samba(todas), indent=2, ensure_ascii=False))
        else:
            with open(a.json, encoding="utf-8") as f:
                pol = json.load(f)
            sys.stdout.write(escreve_lgpo(de_chromium(pol, a.chave)))
    except (ErroLgpo, OSError, ValueError) as e:
        print("erro: %s" % e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
