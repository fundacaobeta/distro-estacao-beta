#!/usr/bin/env python3
"""Valida os JSON beta.hardware/v1 contra o esquema. Uso: validar.py arquivo.json [...]
Usa o pacote jsonschema se existir; sem ele, faz so a checagem de campos obrigatorios e retorna 2."""
import json
import sys
from pathlib import Path

ESQUEMA = Path(__file__).resolve().parent.parent / "esquema" / "beta.hardware.v1.schema.json"


def main(args):
    esquema = json.loads(ESQUEMA.read_text(encoding="utf-8"))
    try:
        import jsonschema
    except ImportError:
        print("jsonschema nao instalado: validacao completa pulada")
        for a in args:
            d = json.loads(Path(a).read_text(encoding="utf-8-sig"))
            faltam = [k for k in esquema["required"] if k not in d]
            if faltam:
                print(f"FALHA {a}: faltam {faltam}")
                return 1
        return 2
    jsonschema.Draft202012Validator.check_schema(esquema)
    ruim = 0
    for a in args:
        d = json.loads(Path(a).read_text(encoding="utf-8-sig"))
        erros = sorted(jsonschema.Draft202012Validator(esquema).iter_errors(d), key=lambda e: list(e.path))
        if erros:
            ruim += 1
            print(f"FALHA {a}")
            for e in erros[:8]:
                print("  ", "/".join(map(str, e.path)), e.message[:140])
        else:
            print(f"ok    {a}")
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
