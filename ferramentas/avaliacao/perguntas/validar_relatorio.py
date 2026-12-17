#!/usr/bin/env python3
"""Valida relatórios de frente de agente (JSON) contra relatorio-agente.schema.json.

Uso: validar_relatorio.py ARQUIVO.json [...]
Saída 0 se todos válidos, 1 se algum inválido, 2 em erro de leitura.
"""
import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

SCHEMA = Path(__file__).resolve().parent / "relatorio-agente.schema.json"


def valida(relatorio, schema=None):
    """Devolve a lista de mensagens de erro (vazia se válido)."""
    if schema is None:
        schema = json.loads(SCHEMA.read_text(encoding="utf-8"))
    v = Draft202012Validator(schema)
    erros = sorted(v.iter_errors(relatorio), key=lambda e: list(map(str, e.absolute_path)))
    return [("/".join(map(str, e.absolute_path)) or "(raiz)") + ": " + e.message for e in erros]


def main(argv):
    if not argv:
        print(__doc__, file=sys.stderr)
        return 2
    rc = 0
    for arq in argv:
        try:
            dados = json.loads(Path(arq).read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            print(f"ERRO {arq}: {e}", file=sys.stderr)
            return 2
        erros = valida(dados)
        if erros:
            rc = 1
            print(f"INVÁLIDO {arq}")
            for e in erros:
                print(f"  - {e}")
        else:
            print(f"ok {arq}")
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
