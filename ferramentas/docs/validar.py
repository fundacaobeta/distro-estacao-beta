#!/usr/bin/env python3
"""Valida a documentação (uso: python3 ferramentas/docs/validar.py): estrutura das specs, ADRs no formato Nygard, links relativos e referências numeradas."""
import os, re, sys, glob

R = os.environ.get("REPO_ROOT") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
erros, avisos = [], []

# 1) Estrutura das specs
specs = sorted({os.path.dirname(p) for p in glob.glob(f"{R}/docs/specs/*/*/*.md")})
for d in specs:
    for f in ("spec.md", "plan.md", "tasks.md"):
        if not os.path.exists(os.path.join(d, f)):
            erros.append(f"spec sem {f}: {os.path.relpath(d, R)}")
roadmap = open(f"{R}/docs/specs/ROADMAP.md").read()
for d in specs:
    rel = os.path.relpath(d, f"{R}/docs/specs")
    if f"({rel}/spec.md)" not in roadmap:
        erros.append(f"spec fora do ROADMAP: {rel}")

# 2) ADRs: seções Nygard e presença no índice
indice = open(f"{R}/docs/adr/README.md").read()
for p in glob.glob(f"{R}/docs/adr/*/*.md"):
    t = open(p).read()
    for s in ("## Contexto", "## Decisão", "## Status", "## Consequências"):
        if s not in t:
            erros.append(f"ADR sem '{s}': {os.path.relpath(p, R)}")
    rel = os.path.relpath(p, f"{R}/docs/adr")
    if f"({rel})" not in indice:
        erros.append(f"ADR fora do índice: {rel}")

# 3) Links relativos em todos os .md
import subprocess
def _versionaveis():
    # Só arquivos versionados ou novos não ignorados; pastas ignoradas (.venv, bin/, caches) ficam de fora.
    try:
        s = subprocess.run(["git", "-C", R, "ls-files", "-co", "--exclude-standard", "*.md"], capture_output=True, text=True, check=True).stdout
        return [os.path.join(R, l) for l in s.splitlines() if l and os.path.exists(os.path.join(R, l))]
    except Exception:
        return glob.glob(f"{R}/**/*.md", recursive=True)

for p in _versionaveis():
    t = open(p).read()
    for m in re.finditer(r"\]\(([^)#\s]+)(#[^)]*)?\)", t):
        alvo = m.group(1)
        if re.match(r"[a-z]+://", alvo) or alvo.startswith("mailto:"):
            continue
        caminho = os.path.normpath(os.path.join(os.path.dirname(p), alvo))
        if not os.path.exists(caminho):
            erros.append(f"link quebrado em {os.path.relpath(p, R)}: {alvo}")

# 4) Referências por caminho curto `dominio/nome` (ADR ou spec) que não existem
adrs = {os.path.relpath(p, f"{R}/docs/adr")[:-3] for p in glob.glob(f"{R}/docs/adr/*/*.md")}
specn = {os.path.relpath(d, f"{R}/docs/specs") for d in specs}
dominios = "produto|estacao|identidade|gestao|aplicativos|servidores|seguranca|hardware|setores|laboratorio"
for p in glob.glob(f"{R}/docs/**/*.md", recursive=True):
    t = open(p).read()
    for m in re.finditer(rf"`(?:docs/adr/|docs/specs/)?((?:{dominios})/[a-z0-9-]+)(?:\.md)?`", t):
        ref = m.group(1)
        if ref not in adrs and ref not in specn:
            avisos.append(f"referência inexistente em {os.path.relpath(p, R)}: {ref}")
    for m in re.finditer(r"\b(ADR[ -]?0\d{3}|[Ss]pec 0\d\d)\b", t):
        avisos.append(f"referência numerada em {os.path.relpath(p, R)}: {m.group(1)}")

print(f"specs: {len(specs)} | ADRs: {len(adrs)}")
print(f"ERROS ({len(erros)}):"); [print("  ", e) for e in sorted(set(erros))]
print(f"AVISOS ({len(set(avisos))}):"); [print("  ", a) for a in sorted(set(avisos))]
sys.exit(1 if erros else 0)
