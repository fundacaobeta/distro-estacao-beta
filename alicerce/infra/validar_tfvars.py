"""Valida arquivos tenant.auto.tfvars.json contra tfvars.schema.json.

Uso: validar_tfvars.py <arquivo.json>...            todos devem ser válidos
     validar_tfvars.py --invalidos <arquivo.json>... todos devem ser rejeitados
"""
import json
import sys
from pathlib import Path

import jsonschema

AQUI = Path(__file__).resolve().parent
schema = json.loads((AQUI / "tfvars.schema.json").read_text(encoding="utf-8"))
jsonschema.Draft202012Validator.check_schema(schema)
validador = jsonschema.Draft202012Validator(schema)

esperar_invalido = sys.argv[1] == "--invalidos"
arquivos = sys.argv[2:] if esperar_invalido else sys.argv[1:]
if not arquivos:
    sys.exit("uso: validar_tfvars.py [--invalidos] arquivo.json...")

falhou = False
for nome in arquivos:
    erros = sorted(validador.iter_errors(json.loads(Path(nome).read_text(encoding="utf-8"))), key=str)
    if esperar_invalido and not erros:
        print(f"FALHA {nome}: devia ser rejeitado")
        falhou = True
    elif not esperar_invalido and erros:
        print(f"FALHA {nome}: {erros[0].message}")
        falhou = True
    else:
        print(f"ok    {nome}")
sys.exit(1 if falhou else 0)
