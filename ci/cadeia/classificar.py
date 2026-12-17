#!/usr/bin/env python3
"""Classifica a saída de cada scanner em 'bloqueia' ou 'avisa' (política R4).

Uso: classificar.py <ferramenta> <arquivo-de-saida> [permitidos.toml]
Imprime linhas TSV: ferramenta, classe, arquivo, regra, severidade, detalhe.
Classes: bloqueia, avisa e isenta (achado coberto por uma [[cadeia.excecoes]]
do permitidos.toml, que exige ferramenta, regra, caminho e motivo; o motivo
vai no detalhe).
Código de saída 0 sempre; quem decide é o varrer.sh pela contagem.
"""
import json
import os
import re
import sys

# Checkov sem a API paga da Prisma devolve severity null. Estes IDs equivalem
# a misconfig alta e bloqueiam;
# o resto avisa. Ampliar só por PR.
CHECKOV_ALTA = {
    "CKV_DOCKER_1",   # porta 22 exposta
    "CKV_DOCKER_3",   # sem USER: contêiner roda como root
    "CKV_DOCKER_8",   # último USER é root
    "CKV2_GHA_1",     # permissions: write-all
    "CKV_GHA_1",      # ACTIONS_ALLOW_UNSECURE_COMMANDS
    "CKV_GHA_2",      # injeção de shell com contexto não confiável
    "CKV_GHA_7",      # workflow_dispatch com inputs no build
}


def carregar_excecoes(caminho):
    """Lê [[cadeia.excecoes]]. Entrada sem ferramenta, regra, caminho e motivo é erro."""
    if not caminho or not os.path.isfile(caminho):
        return []
    import tomllib
    with open(caminho, "rb") as f:
        itens = tomllib.load(f).get("cadeia", {}).get("excecoes", [])
    for e in itens:
        faltam = [k for k in ("ferramenta", "regra", "caminho", "motivo") if not str(e.get(k, "")).strip()]
        if faltam:
            sys.exit(f"excecao sem {', '.join(faltam)} em {caminho}: {e}")
    return [(e["ferramenta"], e["regra"], re.compile(e["caminho"]), e["motivo"]) for e in itens]


def aplicar_excecoes(linhas, excecoes):
    """Troca a classe 'bloqueia' por 'isenta' quando uma exceção cobre ferramenta, regra e arquivo."""
    for l in linhas:
        ferr, classe, loc, regra = l[0], l[1], l[2], l[3]
        if classe == "bloqueia":
            arq = loc.rsplit(":", 1)[0] if re.search(r":\d+$", loc) else loc
            for f, r, rx, motivo in excecoes:
                if f == ferr and r in ("*", regra) and rx.search(arq):
                    l = (ferr, "isenta", loc, regra, l[4], f"isento: {motivo}")
                    break
        yield l


def sarif(ferr, d, bloqueia_se):
    for run in d.get("runs", []):
        for r in run.get("results", []):
            nivel = r.get("level", "warning")
            loc = (r.get("locations") or [{}])[0].get("physicalLocation", {})
            arq = loc.get("artifactLocation", {}).get("uri", "?")
            lin = loc.get("region", {}).get("startLine", "")
            msg = r.get("message", {}).get("text", "").replace("\n", " ")[:120]
            yield (ferr, "bloqueia" if bloqueia_se(nivel) else "avisa",
                   f"{arq}:{lin}" if lin else arq, r.get("ruleId", "?"), nivel, msg)


def main():
    ferr, caminho = sys.argv[1], sys.argv[2]
    with open(caminho, encoding="utf-8") as f:
        texto = f.read().strip()
    d = json.loads(texto) if texto else {}
    linhas = []
    if ferr in ("gitleaks", "gitleaks-historico"):
        linhas = sarif(ferr, d, lambda n: True)
    elif ferr == "hadolint":
        linhas = sarif(ferr, d, lambda n: n == "error")
    elif ferr == "zizmor":
        linhas = sarif(ferr, d, lambda n: n == "error")
    elif ferr == "grype":
        out = []
        for m in d.get("matches") or []:
            v, a = m.get("vulnerability", {}), m.get("artifact", {})
            sev = (v.get("severity") or "?").upper()
            fix = v.get("fix") or {}
            corrigivel = fix.get("state") == "fixed" and bool(fix.get("versions"))
            locs = a.get("locations") or [{}]
            alvo = (locs[0].get("path") or "?").lstrip("/")
            out.append((ferr, "bloqueia" if sev in ("HIGH", "CRITICAL") and corrigivel else "avisa",
                        alvo, v.get("id", "?"), sev,
                        f'{a.get("name")} {a.get("version")} corrige={",".join(fix.get("versions") or []) or "nao"}'))
        linhas = out
    elif ferr == "checkov":
        out = []
        for r in (d if isinstance(d, list) else [d]):
            for c in (r.get("results") or {}).get("failed_checks") or []:
                cid = c.get("check_id", "?")
                lin = (c.get("file_line_range") or [""])[0]
                out.append((ferr, "bloqueia" if cid in CHECKOV_ALTA else "avisa",
                            f'{(c.get("file_path") or "?").lstrip("/")}:{lin}', cid,
                            c.get("severity") or "sem-severidade", (c.get("check_name") or "")[:120]))
        linhas = out
    elif ferr == "shellcheck":
        out = []
        for c in d.get("comments", []):
            nivel = c.get("level", "?")
            out.append((ferr, "bloqueia" if nivel in ("error", "warning") else "avisa",
                        f'{c["file"]}:{c["line"]}', f'SC{c["code"]}', nivel, c.get("message", "")[:120]))
        linhas = out
    elif ferr == "actionlint":
        linhas = [(ferr, "bloqueia", f'{e["filepath"]}:{e["line"]}', e.get("kind", "?"), "error",
                   e.get("message", "")[:120]) for e in (d if isinstance(d, list) else [])]
    else:
        sys.exit(f"ferramenta desconhecida: {ferr}")
    if ferr not in ("gitleaks", "gitleaks-historico"):  # segredo nunca é isento
        cfg = sys.argv[3] if len(sys.argv) > 3 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "permitidos.toml")
        linhas = aplicar_excecoes(linhas, carregar_excecoes(cfg))
    for l in linhas:
        print("\t".join(str(x) for x in l))


if __name__ == "__main__":
    main()
