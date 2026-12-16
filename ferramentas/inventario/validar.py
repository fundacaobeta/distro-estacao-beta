#!/usr/bin/env python3
"""Valida JSON de inventario contra esquema/beta.inventario.v1.schema.json.

Uso:
    python3 validar.py ARQUIVO_OU_DIRETORIO [...]
    python3 validar.py --esquema OUTRO.schema.json DIR

Sai com codigo 0 se tudo valido, 1 se algum arquivo falhar, 2 em erro de uso.

Implementa so o subconjunto do JSON Schema (2020-12) que o esquema usa: type
(inclusive lista), enum, const, required, properties, additionalProperties
(booleano), items, minimum, maximum, pattern. Assim roda em qualquer maquina
com Python 3, sem instalar o pacote jsonschema. Se o pacote existir, a opcao
--com-jsonschema valida tambem por ele (conferencia cruzada).
"""
import argparse
import json
import os
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
ESQUEMA_PADRAO = os.path.join(AQUI, "esquema", "beta.inventario.v1.schema.json")

_TIPOS = {
    "object": lambda v: isinstance(v, dict),
    "array": lambda v: isinstance(v, list),
    "string": lambda v: isinstance(v, str),
    "boolean": lambda v: isinstance(v, bool),
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: isinstance(v, (int, float)) and not isinstance(v, bool),
    "null": lambda v: v is None,
}


def carregar_esquema(caminho=None):
    with open(caminho or ESQUEMA_PADRAO, encoding="utf-8") as f:
        return json.load(f)


def _valida(v, s, caminho, erros):
    if "const" in s and v != s["const"]:
        erros.append("%s: esperado %r" % (caminho, s["const"]))
        return
    if "enum" in s and v not in s["enum"]:
        erros.append("%s: valor %r fora de %r" % (caminho, v, s["enum"]))
        return
    if "type" in s:
        tipos = s["type"] if isinstance(s["type"], list) else [s["type"]]
        if not any(_TIPOS[t](v) for t in tipos):
            erros.append("%s: tipo %s, esperado %s" % (caminho, type(v).__name__, "|".join(tipos)))
            return
    if isinstance(v, bool):
        return
    if isinstance(v, (int, float)):
        if "minimum" in s and v < s["minimum"]:
            erros.append("%s: %r abaixo do minimo %r" % (caminho, v, s["minimum"]))
        if "maximum" in s and v > s["maximum"]:
            erros.append("%s: %r acima do maximo %r" % (caminho, v, s["maximum"]))
    if isinstance(v, str) and "pattern" in s and not re.search(s["pattern"], v):
        erros.append("%s: %r nao casa com %s" % (caminho, v, s["pattern"]))
    if isinstance(v, dict):
        for chave in s.get("required", []):
            if chave not in v:
                erros.append("%s: falta o campo obrigatorio '%s'" % (caminho, chave))
        props = s.get("properties", {})
        for chave, valor in v.items():
            if chave in props:
                _valida(valor, props[chave], "%s.%s" % (caminho, chave), erros)
            elif s.get("additionalProperties") is False:
                erros.append("%s: campo '%s' nao previsto no esquema" % (caminho, chave))
    if isinstance(v, list) and "items" in s:
        for i, item in enumerate(v):
            _valida(item, s["items"], "%s[%d]" % (caminho, i), erros)


def validar_dado(dado, esquema=None):
    """Devolve a lista de erros (vazia se valido)."""
    erros = []
    _valida(dado, esquema or carregar_esquema(), "$", erros)
    return erros


def validar_com_jsonschema(dado, esquema):
    import jsonschema  # opcional
    v = jsonschema.Draft202012Validator(esquema)
    return ["%s: %s" % ("$" + "".join("[%r]" % p for p in e.absolute_path), e.message)
            for e in v.iter_errors(dado)]


def _arquivos(caminhos):
    for c in caminhos:
        if os.path.isdir(c):
            for raiz, _d, nomes in os.walk(c):
                for n in sorted(nomes):
                    if n.lower().endswith(".json"):
                        yield os.path.join(raiz, n)
        else:
            yield c


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("caminhos", nargs="+", help="arquivos .json ou diretorios")
    ap.add_argument("--esquema", default=ESQUEMA_PADRAO)
    ap.add_argument("--com-jsonschema", action="store_true",
                    help="valida tambem com o pacote jsonschema, se instalado")
    ap.add_argument("-q", "--quieto", action="store_true", help="so imprime falhas e o total")
    args = ap.parse_args(argv)

    try:
        esquema = carregar_esquema(args.esquema)
    except (OSError, ValueError) as exc:
        print("erro ao ler o esquema: %s" % exc, file=sys.stderr)
        return 2
    total = ruins = 0
    for arq in _arquivos(args.caminhos):
        total += 1
        try:
            with open(arq, encoding="utf-8") as f:
                dado = json.load(f)
        except (OSError, ValueError) as exc:
            erros = ["JSON ilegivel: %s" % exc]
        else:
            erros = validar_dado(dado, esquema)
            if args.com_jsonschema:
                extra = validar_com_jsonschema(dado, esquema)
                if bool(extra) != bool(erros):
                    erros.append("divergencia com jsonschema: %s" % extra[:3])
        if erros:
            ruins += 1
            print("FALHOU %s" % arq)
            for e in erros[:20]:
                print("  - %s" % e)
        elif not args.quieto:
            print("ok     %s" % arq)
    print("%d arquivo(s), %d com erro" % (total, ruins))
    if total == 0:
        return 2
    return 1 if ruins else 0


if __name__ == "__main__":
    sys.exit(main())
