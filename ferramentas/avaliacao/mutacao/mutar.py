#!/usr/bin/env python3
"""Teste de mutacao das baterias de travas (spec laboratorio/avaliacao-de-qualidade, R4/CA4).

Para cada mutacao: copia as pastas da bateria para um diretorio temporario (o repositorio
real nunca e alterado), aplica UMA mutacao de texto literal, roda a bateria e registra:
  morta         a bateria falhou (codigo != 0): a trava esta protegida por teste;
  sobrevivente  a bateria passou: nada no teste enxerga a mudanca (achado real);
  inaplicavel   o trecho a mutar nao existe mais (a definicao precisa de ajuste);
  timeout       a bateria passou do limite de tempo.
Antes das mutacoes roda a bateria sem mutar; se ela ja falha, a bateria e `invalida`.

Uso: mutar.py [--raiz DIR] [--definicao baterias.json] [--saida mutacao.json]
             [--bateria NOME ...] [--amostra N] [--workers N]
Saida: JSON; codigo 0 quando a ferramenta rodou (sobreviventes nao mudam o codigo), 2 em erro de uso.
Formato da definicao: ver baterias.json. Mutacao = {id, arquivo, regra, descricao, procurar,
trocar} (texto literal, 1a ocorrencia) ou {..., apagar_linha: true} (apaga a linha do trecho).
"""
import argparse
import concurrent.futures
import datetime
import json
import os
import shutil
import subprocess
import sys
import tempfile

IGNORAR = shutil.ignore_patterns("__pycache__", ".venv", "target", ".git", "node_modules", "*.pyc")


def python_do_repo(raiz):
    p = os.path.join(raiz, ".venv", "bin", "python")
    return p if os.access(p, os.X_OK) else sys.executable


def preparar(raiz, bateria, destino):
    for rel in bateria["copiar"]:
        origem = os.path.join(raiz, rel)
        alvo = os.path.join(destino, rel)
        os.makedirs(os.path.dirname(alvo), exist_ok=True)
        if os.path.isdir(origem):
            shutil.copytree(origem, alvo, ignore=IGNORAR)
        else:
            shutil.copy2(origem, alvo)


def aplicar(destino, m):
    """Aplica a mutacao no diretorio temporario. Devolve None se der certo, ou o motivo."""
    caminho = os.path.join(destino, m["arquivo"])
    if not os.path.isfile(caminho):
        return f"arquivo {m['arquivo']} nao existe"
    with open(caminho, encoding="utf-8") as f:
        texto = f.read()
    achado = m["procurar"]
    i = texto.find(achado)
    while i >= 0:  # ignora ocorrencias dentro de comentario
        ini = texto.rfind("\n", 0, i) + 1
        if not texto[ini:].lstrip().startswith(("#", "//", "<!--")):
            break
        i = texto.find(achado, i + 1)
    if i < 0:
        return f"trecho nao encontrado fora de comentario: {achado!r}"
    if m.get("apagar_linha"):
        ini = texto.rfind("\n", 0, i) + 1
        fim = texto.find("\n", i)
        fim = len(texto) if fim < 0 else fim + 1
        novo = texto[:ini] + texto[fim:]
    else:
        if m["trocar"] == achado:
            return "mutacao nao muda nada"
        novo = texto[:i] + m["trocar"] + texto[i + len(achado):]
    os.chmod(caminho, os.stat(caminho).st_mode | 0o200)  # a copia pode ter modo 0440 (sudoers)
    with open(caminho, "w", encoding="utf-8") as f:
        f.write(novo)
    return None


def rodar(destino, bateria, py):
    env = dict(os.environ)
    env.pop("BETA_COM_DOCKER", None)
    env["PY"] = py
    try:
        r = subprocess.run(bateria["comando"], shell=True, cwd=destino, env=env, capture_output=True,
                           text=True, timeout=bateria.get("timeout_s", 180))
    except subprocess.TimeoutExpired:
        return None, "timeout"
    saida = (r.stdout + r.stderr).strip().splitlines()
    falhas = [l for l in saida if "FALHA" in l or "falha" in l.lower() or "FAIL" in l or "Error" in l]
    return r.returncode, (falhas or saida[-1:] or [""])[0][:300]


def tarefa(raiz, bateria, m, py):
    """Uma execucao (m=None e a linha de base). Devolve dict com o resultado."""
    destino = tempfile.mkdtemp(prefix="mutacao-")
    try:
        preparar(raiz, bateria, destino)
        if m is not None:
            erro = aplicar(destino, m)
            if erro:
                return {"resultado": "inaplicavel", "detalhe": erro}
        codigo, linha = rodar(destino, bateria, py)
        if codigo is None:
            return {"resultado": "timeout", "detalhe": f"mais de {bateria.get('timeout_s', 180)} s"}
        if m is None:
            return {"resultado": "base-ok" if codigo == 0 else "base-falha", "detalhe": linha if codigo else ""}
        return {"resultado": "sobrevivente" if codigo == 0 else "morta", "detalhe": linha if codigo else ""}
    except OSError as e:
        return {"resultado": "inaplicavel", "detalhe": f"erro de arquivo: {e}"}
    finally:
        shutil.rmtree(destino, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    aqui = os.path.dirname(os.path.abspath(__file__))
    ap.add_argument("--raiz", default=os.path.abspath(os.path.join(aqui, "..", "..", "..")))
    ap.add_argument("--definicao", default=os.path.join(aqui, "baterias.json"))
    ap.add_argument("--saida", default=None)
    ap.add_argument("--bateria", action="append")
    ap.add_argument("--amostra", type=int, default=None, help="no maximo N mutacoes por bateria (as primeiras)")
    ap.add_argument("--workers", type=int, default=4)
    a = ap.parse_args()
    raiz = os.path.abspath(a.raiz)
    try:
        defs = json.load(open(a.definicao, encoding="utf-8"))["baterias"]
    except (OSError, ValueError, KeyError) as e:
        print(f"definicao invalida: {e}", file=sys.stderr)
        return 2
    if a.bateria:
        defs = [b for b in defs if b["nome"] in a.bateria]
        if not defs:
            print("nenhuma bateria com esse nome", file=sys.stderr)
            return 2
    py = python_do_repo(raiz)
    inicio = datetime.datetime.now(datetime.timezone.utc)

    trabalhos = []  # (indice da bateria, mutacao ou None)
    for bi, b in enumerate(defs):
        trabalhos.append((bi, None))
        muts = b["mutacoes"]
        limite = a.amostra if a.amostra is not None else b.get("amostra_max")
        for m in (muts[:limite] if limite else muts):
            trabalhos.append((bi, m))

    resultados = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, a.workers)) as ex:
        fut = {ex.submit(tarefa, raiz, defs[bi], m, py): (bi, m) for bi, m in trabalhos}
        for f in concurrent.futures.as_completed(fut):
            bi, m = fut[f]
            resultados[(bi, m["id"] if m else None)] = f.result()

    saida = {"gerado": inicio.strftime("%Y-%m-%dT%H:%M:%SZ"), "baterias": []}
    for bi, b in enumerate(defs):
        base = resultados[(bi, None)]
        item = {"nome": b["nome"], "descricao": b.get("descricao", ""), "comando": b["comando"],
                "base": base["resultado"], "mutacoes": []}
        if base["resultado"] != "base-ok":
            item["base_detalhe"] = base["detalhe"]
        for m in b["mutacoes"]:
            r = resultados.get((bi, m["id"]))
            if r is None:
                continue  # fora da amostra
            item["mutacoes"].append({"id": m["id"], "arquivo": m["arquivo"], "regra": m["regra"],
                                     "descricao": m["descricao"], **r})
        if item["base"] != "base-ok":  # base quebrada mata qualquer mutacao: nao vale
            for x in item["mutacoes"]:
                x["resultado"], x["detalhe"] = "nao-avaliada", "a bateria falha sem mutacao"
        validas = [x for x in item["mutacoes"] if x["resultado"] in ("morta", "sobrevivente")]
        mortas = sum(1 for x in validas if x["resultado"] == "morta")
        item["total"] = len(validas)
        item["mortas"] = mortas
        item["sobreviventes"] = len(validas) - mortas
        item["inaplicaveis"] = sum(1 for x in item["mutacoes"] if x["resultado"] in ("inaplicavel", "timeout"))
        item["taxa_mortas"] = round(mortas / len(validas), 3) if validas and item["base"] == "base-ok" else None
        saida["baterias"].append(item)

    destino = a.saida or os.path.join(aqui, "..", "saida", "mutacao.json")
    os.makedirs(os.path.dirname(os.path.abspath(destino)), exist_ok=True)
    with open(destino, "w", encoding="utf-8") as f:
        json.dump(saida, f, ensure_ascii=False, indent=2)
        f.write("\n")

    for b in saida["baterias"]:
        if b["base"] != "base-ok":
            print(f"INVALIDA {b['nome']}: a bateria falha sem mutacao ({b.get('base_detalhe', '')})")
            continue
        taxa = f"{b['taxa_mortas']:.0%}" if b["taxa_mortas"] is not None else "sem mutacao valida"
        print(f"{b['nome']}: {b['mortas']}/{b['total']} mortas ({taxa}); {b['inaplicaveis']} inaplicaveis/timeout")
        for x in b["mutacoes"]:
            if x["resultado"] == "sobrevivente":
                print(f"  SOBREVIVENTE {x['id']}: {x['arquivo']} [{x['regra']}] {x['descricao']}")
            elif x["resultado"] in ("inaplicavel", "timeout"):
                print(f"  {x['resultado'].upper()} {x['id']}: {x['detalhe']}")
    print(f"saida: {destino}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
