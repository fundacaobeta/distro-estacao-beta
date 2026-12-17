#!/usr/bin/env python3
"""R2 (laboratorio/avaliacao-de-qualidade): rastreabilidade de CA das specs para os testes.

Extrai R<n> e CA<n> de docs/specs/*/*/spec.md, procura marcas `CA<n> dominio/feature`
nos arquivos de teste e classifica cada CA em automatico, conteiner, humano ou descoberto.
Nao bloqueia: sempre sai com 0 (aviso e numeros).

Marca: comentario com um ou mais IDs e a spec, por exemplo
    # CA3 CA5 gestao/configuracao-como-codigo
    // CA2, CA4 estacao/politicas-da-estacao [conteiner]
`[conteiner]` na marca, ou BETA_COM_DOCKER nas 25 linhas seguintes, classifica como conteiner.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
SAIDA = RAIZ / "ferramentas/avaliacao/saida/rastreio.json"

# Formatos reais: "- **CA3 (R2).**", "- **R1. Titulo.**" e "- CA1 (R7)." (sem negrito).
RE_ITEM = re.compile(r"^\s*[-*]\s+(?:\*\*)?(CA|R)(\d+)\b")
RE_MARCA = re.compile(r"((?:\bCA\d+\b[\s,;]*)+)\s*([a-z]+/[a-z0-9-]+)")
RE_ARQ_TESTE = re.compile(
    r"(^|/)(testar\.sh|test_[^/]*\.py|[^/]*_test\.py|[^/]*\.test\.(js|mjs)|pwsh\.sh)$"
    r"|(^|/)(tests?|testes)/[^/]+\.(rs|py|sh|js|mjs|ps1)$"
)
JANELA_DOCKER = 25


def arquivos_git(raiz):
    """Arquivos versionados ou novos e nao ignorados (leitura)."""
    try:
        out = subprocess.run(
            ["git", "ls-files", "-co", "--exclude-standard", "-z"],
            cwd=raiz, capture_output=True, check=True,
        ).stdout.decode("utf-8", "replace")
        return [p for p in out.split("\0") if p]
    except (OSError, subprocess.CalledProcessError):
        achados = []
        for d, ds, fs in os.walk(raiz):
            ds[:] = [x for x in ds if x not in (".venv", ".git", "target", "node_modules")]
            for f in fs:
                achados.append(str((Path(d) / f).relative_to(raiz)))
        return achados


def ler_specs(raiz):
    specs = {}
    for sp in sorted((raiz / "docs/specs").glob("*/*/spec.md")):
        nome = f"{sp.parent.parent.name}/{sp.parent.name}"
        rs, cas = {}, {}
        for i, linha in enumerate(sp.read_text(encoding="utf-8").splitlines(), 1):
            m = RE_ITEM.match(linha)
            if not m:
                continue
            tipo, n = m.group(1), int(m.group(2))
            alvo = cas if tipo == "CA" else rs
            if n in alvo:
                continue
            alvo[n] = {"linha": i, "humano": "[humano]" in linha,
                       "texto": linha.strip()[:160]}
        # [humano] nas tarefas que citam o CA
        tasks = sp.parent / "tasks.md"
        if tasks.exists():
            for linha in tasks.read_text(encoding="utf-8").splitlines():
                if "[humano]" in linha and not linha.lstrip().startswith("Legenda"):
                    for n in map(int, re.findall(r"\bCA(\d+)\b", linha)):
                        if n in cas:
                            cas[n]["humano"] = True
        specs[nome] = {"caminho": str(sp.relative_to(raiz)), "R": rs, "CA": cas}
    return specs


def achar_marcas(raiz, conhecidas):
    """Retorna lista de {spec, ca, arquivo, linha, conteiner}."""
    marcas = []
    for rel in arquivos_git(raiz):
        if rel.startswith((".venv/", "docs/", "ferramentas/avaliacao/")):
            continue
        if not RE_ARQ_TESTE.search(rel):
            continue
        try:
            linhas = (raiz / rel).read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        for i, linha in enumerate(linhas):
            for m in RE_MARCA.finditer(linha):
                spec = m.group(2)
                if spec not in conhecidas:
                    continue
                janela = "\n".join(linhas[i:i + JANELA_DOCKER])
                cont = "[conteiner]" in linha or "BETA_COM_DOCKER" in janela
                for n in map(int, re.findall(r"CA(\d+)", m.group(1))):
                    marcas.append({"spec": spec, "ca": n, "arquivo": rel,
                                   "linha": i + 1, "conteiner": cont})
    return marcas


def classificar(specs, marcas):
    por_ca = {}
    for m in marcas:
        por_ca.setdefault((m["spec"], m["ca"]), []).append(m)
    resumo = {}
    avisos = []
    for nome, s in specs.items():
        cont = {"automatico": 0, "conteiner": 0, "humano": 0, "descoberto": 0}
        linhas = []
        for n, ca in sorted(s["CA"].items()):
            ms = por_ca.get((nome, n), [])
            if any(not m["conteiner"] for m in ms):
                estado = "automatico"
            elif ms:
                estado = "conteiner"
            elif ca["humano"]:
                estado = "humano"
            else:
                estado = "descoberto"
            cont[estado] += 1
            linhas.append({"ca": f"CA{n}", "estado": estado,
                           "parte_humana": ca["humano"] and estado != "humano",
                           "testes": [f"{m['arquivo']}:{m['linha']}" for m in ms]})
        for m in marcas:
            if m["spec"] == nome and m["ca"] not in s["CA"]:
                avisos.append(f"marca para CA{m['ca']} inexistente em {nome} ({m['arquivo']}:{m['linha']})")
        resumo[nome] = {"spec": s["caminho"], "total_ca": len(s["CA"]),
                        "total_r": len(s["R"]), **cont, "cas": linhas}
    return resumo, sorted(set(avisos))


def gerar(raiz):
    specs = ler_specs(raiz)
    marcas = achar_marcas(raiz, set(specs))
    resumo, avisos = classificar(specs, marcas)
    tot = {k: sum(r[k] for r in resumo.values())
           for k in ("total_ca", "automatico", "conteiner", "humano", "descoberto")}
    return {"modulo": "rastreio", "totais": tot, "specs": resumo, "avisos": avisos}


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--raiz", default=str(RAIZ))
    ap.add_argument("--saida", default=None)
    ap.add_argument("--quieto", action="store_true")
    a = ap.parse_args(argv)
    raiz = Path(a.raiz)
    res = gerar(raiz)
    saida = Path(a.saida) if a.saida else raiz / "ferramentas/avaliacao/saida/rastreio.json"
    saida.parent.mkdir(parents=True, exist_ok=True)
    saida.write_text(json.dumps(res, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not a.quieto:
        print(f"{'spec':58} {'CA':>3} {'auto':>4} {'cont':>4} {'hum':>3} {'desc':>4}")
        for nome, r in res["specs"].items():
            print(f"{nome:58} {r['total_ca']:>3} {r['automatico']:>4} {r['conteiner']:>4} "
                  f"{r['humano']:>3} {r['descoberto']:>4}")
        t = res["totais"]
        print(f"{'TOTAL':58} {t['total_ca']:>3} {t['automatico']:>4} {t['conteiner']:>4} "
              f"{t['humano']:>3} {t['descoberto']:>4}")
        for av in res["avisos"]:
            print("AVISO:", av)
    return 0


if __name__ == "__main__":
    sys.exit(main())
