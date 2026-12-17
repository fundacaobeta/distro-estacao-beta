#!/usr/bin/env python3
"""R6 (laboratorio/avaliacao-de-qualidade): validade de fatos externos.

Lê pesquisa/componentes/licencas.yaml. Cada componente tem o campo `data` (data da verificação da
licença e da versão na fonte). Entrada com mais de 90 dias gera aviso com o nome do componente.
Sem data válida (campo ausente ou "nao_verificado"), usa a data do último commit do arquivo
(`git log -1 --format=%cs`; sem Git ou sem commit, a data de modificação do arquivo) e diz isso no aviso.

Aviso não bloqueia: o código de saída é 0, salvo com --estrito (1 se houver entrada vencida).
"""
import argparse
import datetime as dt
import json
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
ARQUIVO = "pesquisa/componentes/licencas.yaml"


def data_do_arquivo(raiz: Path, caminho: Path):
    """Data do último commit do arquivo; sem commit, a de modificação."""
    try:
        out = subprocess.run(["git", "log", "-1", "--format=%cs", "--", str(caminho)], cwd=raiz,
                             capture_output=True, text=True, check=True).stdout.strip()
        if re.fullmatch(r"\d{4}-\d{2}-\d{2}", out):
            return dt.date.fromisoformat(out), "commit"
    except (OSError, subprocess.CalledProcessError):
        pass
    return dt.date.fromtimestamp(caminho.stat().st_mtime), "modificacao do arquivo"


def entradas(dados):
    c = (dados or {}).get("componentes", {})
    if isinstance(c, dict):
        return list(c.items())
    return [(str(i.get("nome", n)), i) for n, i in enumerate(c)]


def avaliar(raiz: Path, arquivo: str, hoje: dt.date, limite: int):
    import yaml
    caminho = raiz / arquivo
    dados = yaml.safe_load(caminho.read_text(encoding="utf-8"))
    base, origem_base = None, None
    itens = []
    for chave, e in entradas(dados):
        bruto = e.get("data") if isinstance(e, dict) else None
        origem = "campo data do componente"
        try:
            # PyYAML já converte 2026-12-15 em date; aceita também texto
            d = bruto if isinstance(bruto, dt.date) else dt.date.fromisoformat(str(bruto))
        except ValueError:
            if base is None:
                base, origem_base = data_do_arquivo(raiz, caminho)
            d, origem = base, f"{origem_base} do arquivo, porque o componente não tem data de verificação ({bruto!r})"
        idade = (hoje - d).days
        itens.append({"componente": chave, "nome": (e or {}).get("nome", chave) if isinstance(e, dict) else chave,
                      "verificado_em": d.isoformat(), "origem_da_data": origem, "idade_dias": idade,
                      "situacao": "vencido" if idade > limite else "ok"})
    return itens


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--raiz", default=str(RAIZ))
    ap.add_argument("--arquivo", default=ARQUIVO, help="relativo à raiz")
    ap.add_argument("--hoje", default=None, help="AAAA-MM-DD (padrão: hoje); serve aos testes")
    ap.add_argument("--limite", type=int, default=90, help="dias")
    ap.add_argument("--saida", default=None)
    ap.add_argument("--estrito", action="store_true")
    ap.add_argument("--quieto", action="store_true")
    a = ap.parse_args(argv)
    raiz = Path(a.raiz)
    hoje = dt.date.fromisoformat(a.hoje) if a.hoje else dt.date.today()
    itens = avaliar(raiz, a.arquivo, hoje, a.limite)
    venc = [i for i in itens if i["situacao"] == "vencido"]
    res = {"modulo": "validade", "arquivo": a.arquivo, "hoje": hoje.isoformat(), "limite_dias": a.limite,
           "totais": {"entradas": len(itens), "vencidas": len(venc),
                      "sem_data_de_verificacao": sum(1 for i in itens if not i["origem_da_data"].startswith("campo data"))},
           "vencidas": venc, "entradas": itens}
    saida = Path(a.saida) if a.saida else raiz / "ferramentas/avaliacao/saida/validade.json"
    saida.parent.mkdir(parents=True, exist_ok=True)
    saida.write_text(json.dumps(res, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not a.quieto:
        for i in sorted(venc, key=lambda x: -x["idade_dias"]):
            print(f"AVISO: {i['nome']} ({i['componente']}): verificado em {i['verificado_em']}, "
                  f"{i['idade_dias']} dias (limite {a.limite}); origem da data: {i['origem_da_data']}")
        t = res["totais"]
        print(f"validade: {t['entradas']} entrada(s), {t['vencidas']} com mais de {a.limite} dias, "
              f"{t['sem_data_de_verificacao']} sem data de verificação")
    return 1 if (a.estrito and venc) else 0


if __name__ == "__main__":
    sys.exit(main())
