#!/usr/bin/env python3
"""Remove dos resultados qualquer trecho de texto de documento, para poder versionar.

Uso:   sanear.py <entrada> <saida>     (diretórios; copia office.jsonl, layout_*.jsonl, de.jsonl, agentes.jsonl,
                                         gui.jsonl, paginas_word.json, perda_texto*.json)
Regras:
  - perda_texto*.json: remove o campo exemplo_faltam (palavras dos documentos).
  - office.jsonl: em check_resumo remove as listas "mismatches" (fórmulas e células do documento) e "examples",
    trocando cada uma por <nome>_n com a contagem. O resto das medidas fica igual.
  - os demais arquivos só têm medidas e nomes de arquivo do corpus e são copiados sem mudança.
Imprime o que mudou, para conferência."""
import json, os, shutil, sys

if len(sys.argv) != 3:
    sys.exit(__doc__)
ent, sai = sys.argv[1:]
os.makedirs(sai, exist_ok=True)
CAMPOS_TEXTO = ("mismatches", "examples")


def limpa(o):
    if isinstance(o, dict):
        n = {}
        for k, v in o.items():
            if k in CAMPOS_TEXTO and isinstance(v, list):
                n[k + "_n"] = len(v)
            else:
                n[k] = limpa(v)
        return n
    if isinstance(o, list):
        return [limpa(x) for x in o]
    return o


for nome in sorted(os.listdir(ent)):
    src, dst = os.path.join(ent, nome), os.path.join(sai, nome)
    if nome.startswith("perda_texto") and nome.endswith(".json"):
        dados = json.load(open(src, encoding="utf-8"))
        for r in dados:
            r.pop("exemplo_faltam", None)
        json.dump(dados, open(dst, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(nome, "exemplo_faltam removido de", len(dados), "registros")
    elif nome == "office.jsonl":
        n = 0
        with open(src, encoding="utf-8") as fi, open(dst, "w", encoding="utf-8") as fo:
            for l in fi:
                r = json.loads(l)
                if "check_resumo" in r:
                    novo = limpa(r["check_resumo"])
                    n += novo != r["check_resumo"]
                    r["check_resumo"] = novo
                fo.write(json.dumps(r, ensure_ascii=False) + "\n")
        print(nome, "check_resumo limpo em", n, "linhas")
    elif nome.endswith((".jsonl", ".json")):
        shutil.copyfile(src, dst)
        print(nome, "copiado")
