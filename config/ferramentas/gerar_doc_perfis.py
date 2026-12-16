#!/usr/bin/env python3
"""Gera config/nucleo/PERFIS.md a partir de config/nucleo/perfis.yaml.

Uso:
    python gerar_doc_perfis.py            # escreve o arquivo
    python gerar_doc_perfis.py --checar   # sai com 1 se o arquivo estiver desatualizado
"""
from __future__ import annotations

import sys
from pathlib import Path

import yaml

NUCLEO = Path(__file__).resolve().parent.parent / "nucleo"
FAMILIAS = {
    "administracao": "Administração e gestão", "engenharia": "Engenharia, obras e território",
    "saude": "Saúde", "assistencia": "Assistência social", "educacao": "Educação",
    "cultura": "Cultura, comunicação e criação", "seguranca": "Segurança pública e trânsito",
    "legislativo": "Legislativo e controle", "tecnologia": "Tecnologia", "especial": "Uso especial",
}
ABREV = {"municipal": "M", "estadual": "E", "federal": "F"}


def gerar() -> str:
    dados = yaml.safe_load((NUCLEO / "perfis.yaml").read_text(encoding="utf-8"))
    perfis, modulos = dados["perfis"], dados["modulos"]
    l = ["# Perfis de uso e módulos do núcleo Beta", "",
         "Arquivo gerado por `config/ferramentas/gerar_doc_perfis.py` a partir de `perfis.yaml`. Não edite à mão.", "",
         "O instalador pergunta o uso da máquina e aplica o **perfil** ([estacao/instalador-pergunta-o-uso](../../docs/adr/estacao/instalador-pergunta-o-uso.md)). "
         "Os **módulos** somam periféricos, apps e regras ao perfil. Uma prefeitura pode criar perfis próprios no `tenant.yaml`, mas não pode afrouxar as travas do núcleo.", "",
         f"**Total:** {len(perfis)} perfis e {len(modulos)} módulos. **Esferas:** M = municipal, E = estadual e F = federal.", ""]
    por_familia: dict[str, list] = {}
    for slug, p in perfis.items():
        por_familia.setdefault(p.get("familia", "especial"), []).append((slug, p))
    for fam in FAMILIAS:
        if fam not in por_familia:
            continue
        l += [f"## {FAMILIAS[fam]}", "",
              "| Perfil | Para quê | Edição | RAM mín. | GPU | Sessão | Dados | Rede | 24x7 | Esferas | Módulos |",
              "|---|---|---|---|---|---|---|---|---|---|---|"]
        for slug, p in por_familia[fam]:
            esf = "".join(ABREV[e] for e in p.get("esferas", []))
            l.append(f"| `{slug}` | {p['descricao']} | {p.get('edicao_preferida','')} | {p.get('ram_min_gb','')} GB | {p.get('gpu','')} | "
                     f"{p.get('sessao','')} | {p.get('dados','')} | {p.get('rede','')} | {'sim' if p.get('suporte_24x7') else ''} | {esf} | "
                     f"{', '.join(p.get('modulos', []))} |")
        l.append("")
    l += ["## Módulos", "", "| Módulo | O que faz | Perfis que usam |", "|---|---|---|"]
    for m, d in modulos.items():
        usam = [s for s, p in perfis.items() if m in p.get("modulos", [])]
        l.append(f"| `{m}` | {d['descricao']} | {len(usam)} |")
    return "\n".join(l) + "\n"


def main() -> int:
    alvo = NUCLEO / "PERFIS.md"
    novo = gerar()
    if "--checar" in sys.argv:
        if not alvo.exists() or alvo.read_text(encoding="utf-8") != novo:
            print("PERFIS.md desatualizado: rode python config/ferramentas/gerar_doc_perfis.py", file=sys.stderr)
            return 1
        print("PERFIS.md atualizado")
        return 0
    alvo.write_text(novo, encoding="utf-8")
    print(f"escrito {alvo}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
