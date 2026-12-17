#!/usr/bin/env python3
"""Classifica a saída de cada scanner em 'bloqueia' ou 'avisa' (política R4).

Uso: classificar.py <ferramenta> <arquivo-de-saida>
Imprime linhas TSV: ferramenta, classe, arquivo, regra, severidade, detalhe.
Código de saída 0 sempre; quem decide é o varrer.sh pela contagem.
"""
import json
import sys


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
    if ferr == "gitleaks":
        linhas = sarif(ferr, d, lambda n: True)
    elif ferr == "hadolint":
        linhas = sarif(ferr, d, lambda n: n == "error")
    elif ferr == "zizmor":
        linhas = sarif(ferr, d, lambda n: n == "error")
    elif ferr in ("trivy-fs", "trivy-config"):
        out = []
        for res in d.get("Results") or []:
            alvo = res.get("Target", "?")
            for v in res.get("Vulnerabilities") or []:
                grave = v.get("Severity") in ("HIGH", "CRITICAL")
                corrigivel = bool(v.get("FixedVersion"))
                out.append((ferr, "bloqueia" if grave and corrigivel else "avisa", alvo,
                            v["VulnerabilityID"], v.get("Severity", "?"),
                            f'{v.get("PkgName")} {v.get("InstalledVersion")} corrige={v.get("FixedVersion") or "nao"}'))
            for m in res.get("Misconfigurations") or []:
                if m.get("Status") != "FAIL":
                    continue
                grave = m.get("Severity") in ("HIGH", "CRITICAL")
                out.append((ferr, "bloqueia" if grave else "avisa", alvo,
                            m.get("ID", "?"), m.get("Severity", "?"), m.get("Title", "")[:120]))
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
    for l in linhas:
        print("\t".join(str(x) for x in l))


if __name__ == "__main__":
    main()
