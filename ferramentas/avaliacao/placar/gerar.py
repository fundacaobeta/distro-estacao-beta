#!/usr/bin/env python3
"""Gera docs/PLACAR.md a partir dos resultados versionados (spec laboratorio/avaliacao-de-qualidade, R10/CA9).

Nada e digitado a mao: cada valor sai de um arquivo de resultado. Onde nao ha arquivo ou dado,
a linha diz "sem dado". Biblioteca padrao apenas; sem rede.

Uso: gerar.py [--raiz DIR] [--saida docs/PLACAR.md] [--verificar]
  --verificar   nao grava; sai com 1 se o arquivo existente difere do que seria gerado
                (a versao, isto e, o commit curto, e ignorada na comparacao).
"""
import argparse
import collections
import datetime
import glob
import json
import os
import re
import statistics
import subprocess
import sys

SEM = "sem dado"
SEM_META = "sem meta definida"


def jsonl(p):
    with open(p, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


class Ctx:
    def __init__(self, raiz):
        self.raiz = raiz

    def p(self, rel):
        return os.path.join(self.raiz, rel)

    def existe(self, rel):
        return os.path.isfile(self.p(rel))

    def git(self, *args):
        try:
            r = subprocess.run(["git", "-C", self.raiz, *args], capture_output=True, text=True, timeout=20)
            return r.stdout.strip() if r.returncode == 0 else ""
        except (OSError, subprocess.SubprocessError):
            return ""

    def data(self, *rels):
        """Data do resultado: ultimo commit que tocou os arquivos; sem commit, data de modificacao."""
        melhor = ""
        for rel in rels:
            d = self.git("log", "-1", "--format=%cs", "--", rel)
            if not d and os.path.exists(self.p(rel)):
                d = datetime.date.fromtimestamp(os.path.getmtime(self.p(rel))).isoformat()
            melhor = max(melhor, d)
        return melhor or "-"


def pct(n, d):
    return f"{100 * n / d:.0f}%" if d else "-"


def f1(x):
    return f"{x:.1f}".replace(".", ",")


def mib(kib):
    return f"{kib / 1024:.0f}".replace(".", ",")


# --------------------------------------------------------------------------- coletores
# Cada coletor devolve uma lista de linhas (metrica, valor, meta, data, origem).

def contornos_rede(c):
    rel = "estacao/politicas/rede/testes/resultados/rede.tsv"
    if not c.existe(rel):
        return [("Contornos de rede bloqueados, por edição", SEM, SEM_META, "-", rel)]
    por = collections.defaultdict(lambda: [0, 0])
    for l in open(c.p(rel), encoding="utf-8"):
        col = l.rstrip("\n").split("\t")
        if len(col) < 5 or col[0] == "sem-fw" or col[2] != "BLOQUEIA":
            continue
        por[col[0]][1] += 1
        por[col[0]][0] += col[3] == "BLOQUEIA"
    d = c.data(rel)
    meta = "todos os esperados (estacao/travas-shadow-ti R17, CA2)"
    return [(f"Contornos de rede bloqueados, edição {ed}", f"{n} de {t} ({pct(n, t)})", meta, d, rel)
            for ed, (n, t) in sorted(por.items())]


def contornos_execucao(c):
    rel = "estacao/politicas/eventos/bateria/resultados/contornos.tsv"
    if not c.existe(rel):
        return [("Contornos de execução e elevação", SEM, SEM_META, "-", rel)]
    cont = collections.Counter()
    for l in open(c.p(rel), encoding="utf-8"):
        col = l.rstrip("\n").split("\t")
        if len(col) > 1 and col[1] in ("BLOQUEOU", "PASSOU"):
            cont[col[1]] += 1
    t = cont["BLOQUEOU"] + cont["PASSOU"]
    d = c.data(rel)
    return [("Contornos de execução e elevação bloqueados (uma configuração, sem coluna de edição)",
             f"{cont['BLOQUEOU']} de {t} ({pct(cont['BLOQUEOU'], t)}); {cont['PASSOU']} passaram e estão registrados como lacuna",
             "todos os contornos testados (estacao/travas-shadow-ti R17, CA2)", d, rel)]


def artcraft(c):
    ref = "lab/resultados/rodada-1"
    d = c.data(f"{ref}/office.jsonl", f"{ref}/layout_B.jsonl")
    spec = "aplicativos/beta-apps-artcraft"
    out = []
    for cond, nome in (("B", "com fontes métricas"), ("A", "sem fontes métricas, linha de base")):
        rel = f"{ref}/layout_{cond}.jsonl"
        if not c.existe(rel):
            out.append((f"ArtCraft: DOCX com o mesmo número de páginas da régua ({nome})", SEM, SEM_META, "-", rel))
            continue
        docx = [r for r in jsonl(c.p(rel)) if r["ext"] == "docx"]
        n = sum(r["paginas_lo"] == r["paginas_wc"] for r in docx)
        meta = f"pelo menos 67% ({spec} CA3)" if cond == "B" else SEM_META
        out.append((f"ArtCraft: DOCX com o mesmo número de páginas da régua ({nome})",
                    f"{pct(n, len(docx))} ({n} de {len(docx)} DOCX)", meta, d, rel))
    rel = "lab/resultados/rodada-1/office.jsonl"
    if c.existe(rel):
        wc = [r for r in jsonl(c.p(rel)) if r["app"] == "wordcraft" and r["grupo"] == "pncp"]
        n_abre = sum(r["abre_exit"] == 0 for r in wc)
        n_pdf = sum(r["pdf_exit"] == 0 for r in wc)
        out.append(("ArtCraft: WordCraft abre o corpus PNCP", f"{pct(n_abre, len(wc))} ({n_abre} de {len(wc)} documentos)",
                    f"100% (linha de base, {spec} CA5)", d, rel))
        out.append(("ArtCraft: WordCraft gera PDF do corpus PNCP", f"{pct(n_pdf, len(wc))} ({n_pdf} de {len(wc)})",
                    f"99% (linha de base, {spec} CA5)", d, rel))
        mis = tot = 0
        for r in jsonl(c.p(rel)):
            if r["app"] == "gridcraft" and r.get("check_resumo"):
                t = r["check_resumo"]["totals"]
                mis += t["mismatched"]
                tot += t["formulaCells"]
        out.append(("ArtCraft: GridCraft, células com fórmula divergentes", f"{mis} de {tot}",
                    f"no máximo 7 de 16.893 ({spec} CA5)", d, rel))
    else:
        out.append(("ArtCraft: abertura, PDF e fórmulas", SEM, SEM_META, "-", rel))
    rel = "lab/resultados/rodada-1/perda_texto_pdf.json"
    if c.existe(rel):
        pn = [r for r in json.load(open(c.p(rel), encoding="utf-8")) if r["grupo"] == "pncp"]
        falt, pal = sum(r["faltam"] for r in pn), sum(r["palavras"] for r in pn)
        out.append(("ArtCraft: palavras perdidas no PDF (corpus PNCP)", f"{100 * falt / pal:.2f}% ({falt} de {pal} palavras)".replace(".", ","),
                    f"no máximo 0,28% ({spec} CA5)", c.data(rel), rel))
    else:
        out.append(("ArtCraft: palavras perdidas no PDF", SEM, SEM_META, "-", rel))
    return out


def ram(c):
    rel = "lab/resultados/rodada-1/de.jsonl"
    meta = "sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição)"
    if not c.existe(rel):
        return [("RAM por ambiente gráfico", SEM, meta, "-", rel)]
    d = c.data(rel)
    por = collections.defaultdict(list)
    for r in jsonl(c.p(rel)):
        por[(r["sessao"], r["navegador"])].append(r["pss_usuario_kib"])
    out = []
    for (sessao, nav), v in por.items():
        if nav != "nenhum" or sessao == "nenhum":
            continue
        out.append((f"RAM em repouso, sessão {sessao} (PSS do usuário, média de {len(v)} medições)",
                    f"{mib(statistics.mean(v))} MiB", meta, d, rel))
    for (sessao, nav), v in por.items():
        if nav == "nenhum":
            continue
        out.append((f"RAM com navegador, sessão {sessao} + {nav} (PSS do usuário, {len(v)} medição)",
                    f"{mib(statistics.mean(v))} MiB", meta, d, rel))
    rel2 = "lab/resultados/rodada-1/agentes.jsonl"
    if c.existe(rel2):
        a = jsonl(c.p(rel2))
        for k, nome in (("osquery_pss_kib", "osquery"), ("wazuh_pss_kib", "Wazuh")):
            out.append((f"RAM do agente {nome} (PSS, média de {len(a)} amostras)", f"{f1(statistics.mean(r[k] for r in a) / 1024)} MiB",
                        "referência para o agente Beta: até 15 MB (proposta, gestao/agente-beta R8)", c.data(rel2), rel2))
    else:
        out.append(("RAM dos agentes osquery e Wazuh", SEM, SEM_META, "-", rel2))
    rel3 = "lab/resultados/rodada-1/gui.jsonl"
    if c.existe(rel3):
        g = jsonl(c.p(rel3))
        for r in g:
            out.append((f"RAM do {r['app']} aberto ({r['arquivo']}, {'vivo' if r['vivo'] else 'morreu'})",
                        f"{mib(r['pss_kib'])} MiB", SEM_META, c.data(rel3), rel3))
    return out


def dns(c):
    arqs = sorted(glob.glob(c.p("lab/dns/dns/results/perf-*-max.txt")))
    meta = SEM_META
    if not arqs:
        return [("DNS: consultas por segundo no máximo", SEM, meta, "-", "lab/dns/dns/results")]
    out = []
    for a in arqs:
        rel = os.path.relpath(a, c.raiz)
        t = open(a, encoding="utf-8", errors="replace").read()
        q = re.search(r"Queries per second:\s+([\d.]+)", t)
        lost = re.search(r"Queries lost:\s+\d+ \(([\d.]+)%\)", t)
        ini = re.search(r"Started at: \w+ (\w+) +(\d+) [\d:]+ (\d{4})", t)
        data = c.data(rel)
        if ini:
            try:
                data = datetime.datetime.strptime(f"{ini.group(1)} {ini.group(2)} {ini.group(3)}", "%b %d %Y").date().isoformat()
            except ValueError:
                pass
        nome = os.path.basename(a)[len("perf-"):-len("-max.txt")]
        valor = f"{float(q.group(1)):,.0f} QPS".replace(",", ".") + (f", {lost.group(1).replace('.', ',')}% perdidas" if lost else "") if q else SEM
        out.append((f"DNS: {nome}, carga máxima (dnsperf)", valor, meta, data, rel))
    return out


def wine(c):
    rel = "lab/wine/resultados/rodada-1.jsonl"
    if not c.existe(rel):
        return [("Compatibilidade Windows (Wine)", SEM, SEM_META, "-", rel)]
    r = jsonl(c.p(rel))
    cont = collections.Counter(x["resultado"] for x in r)
    vals = "; ".join(f"{k}: {v}" for k, v in sorted(cont.items()))
    datas = sorted(x["data"][:10] for x in r if x.get("data"))
    return [(f"Compatibilidade Windows: {len(r)} programas, resultado do Wine", vals + " (inconclusivo_ambiente = o Wine não iniciou no ambiente do teste)",
             SEM_META, datas[-1] if datas else c.data(rel), rel)]


def instalador(c):
    rels = ["estacao/instalador/decisao/exemplos/manifesto-exemplo.json", "estacao/instalador/decisao/exemplos/sonda-escola-2gb.json"]
    meta = "sem golden externo definido; test_motor_e_exemplos confere que o exemplo bate com o gerador"
    if not all(c.existe(r) for r in rels):
        return [("Instalador: decisão do exemplo", SEM, meta, "-", rels[0])]
    m = json.load(open(c.p(rels[0]), encoding="utf-8"))["configuracao"]
    valor = (f"edição {m['edicao']}, desktop {m['edicao_desktop']}, sugerida pelo hardware {m['edicao_sugerida_hardware']}, "
             f"base {m['base']}, motor {m['motor']}, {len(m.get('avisos', []))} aviso(s) (sonda sintética: escola de 2 GB)")
    return [("Instalador: decisão para a sonda sintética de escola de 2 GB", valor, meta, c.data(*rels), rels[0])]


def scorecard(c):
    rel = "ci/cadeia/scorecard-linha-de-base.json"
    meta = "nota mínima ainda não definida (seguranca/cadeia-de-software-segura R16, CA10)"
    if not c.existe(rel):
        return [("OpenSSF Scorecard", SEM, meta, "-", rel)]
    d = json.load(open(c.p(rel), encoding="utf-8"))
    ch = d.get("checks", [])
    zero = [x["name"] for x in ch if x["score"] == 0]
    sem = sum(1 for x in ch if x["score"] < 0)
    return [("OpenSSF Scorecard: nota geral (linha de base)", f"{d['score']:.1f} de 10 (Scorecard {d['scorecard']['version']}; {len(zero)} de {len(ch)} verificações com nota 0, {sem} sem avaliação)",
             meta, d.get("date", "-")[:10], rel)]


def _ataques(texto):
    """Le o t3-rodada1.txt: secoes '## ataque'; linhas 'id nivel segundos agente descricao' ou 'id - SEM ALERTA em Ns'."""
    sec, atual = collections.OrderedDict(), None
    for l in texto.splitlines():
        if l.startswith("## "):
            atual = sec.setdefault(l[3:].strip(), {"alertas": [], "sem": []})
            continue
        col = l.split("\t")
        if atual is None or len(col) < 3 or not col[0].isdigit():
            continue
        try:
            atual["alertas"].append((float(col[2]), int(col[0]), col[1]))
        except ValueError:
            if "SEM ALERTA" in col[2]:
                atual["sem"].append((int(col[0]), col[2].replace("SEM ALERTA em ", "")))
    return sec


def _recursos(c, rel):
    """ram-*.tsv: 'conteiner<TAB>uso / limite'."""
    itens = []
    for l in open(c.p(rel), encoding="utf-8", errors="replace"):
        col = l.rstrip("\n").split("\t")
        if len(col) == 2:
            itens.append(f"{col[0].replace('beta-deteccao-', '')} {col[1].split('/')[0].strip()}")
    return ", ".join(itens).replace(".", ",")


def deteccao(c):
    pasta = "lab/deteccao/resultados"
    meta = "meta a ratificar (seguranca/deteccao-e-resposta CA3)"
    d = c.p(pasta)
    arqs = sorted(a for a in glob.glob(os.path.join(d, "*")) if os.path.isfile(a) and not os.path.basename(a).startswith(".")) if os.path.isdir(d) else []
    if not arqs:
        return [("Detecção: tempo até o alerta por ataque simulado", SEM, meta, "-", pasta)]
    out = []
    for a in arqs:
        rel = os.path.relpath(a, c.raiz)
        nome = os.path.basename(a)
        data = c.data(rel)
        texto = open(a, encoding="utf-8", errors="replace").read()
        if nome.startswith("t3-"):
            for ataque, r in _ataques(texto).items():
                if not r["alertas"] and not r["sem"]:
                    out.append((f"Detecção: ataque {ataque}, tempo até o alerta", SEM, meta, data, rel))
                    continue
                partes = []
                if r["alertas"]:
                    t, regra, nivel = min(r["alertas"])
                    partes.append(f"primeiro alerta em {t:.2f} s (regra {regra}, nível {nivel}; {len(r['alertas'])} alerta(s))".replace(".", ","))
                if r["sem"]:
                    partes.append("sem alerta das regras " + ", ".join(f"{i} em {t}" for i, t in r["sem"]))
                out.append((f"Detecção: ataque {ataque}, tempo até o alerta", "; ".join(partes), meta, data, rel))
        elif nome.startswith("ram-"):
            out.append((f"Detecção: RAM dos contêineres ({nome[4:-4].replace('-', ' ')})", _recursos(c, rel), SEM_META, data, rel))
    return out


def mutacao(c):
    rel = "ferramentas/avaliacao/saida/mutacao.json"
    meta = "pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa"
    if not c.existe(rel):
        return [("Mutação das baterias de travas", f"{SEM} (rode make avaliar; o resultado não é versionado)", meta, "-", rel)]
    d = json.load(open(c.p(rel), encoding="utf-8"))
    out = []
    for b in d["baterias"]:
        if b["base"] != "base-ok":
            valor = "bateria falha sem mutação; nada medido"
        else:
            valor = f"{b['mortas']} de {b['total']} mutações mortas ({pct(b['mortas'], b['total'])}); {b['sobreviventes']} sobreviventes"
        out.append((f"Mutação: bateria {b['nome']}", valor, meta, d["gerado"][:10], rel))
    return out


SECOES = [
    ("Travas e contornos", [contornos_rede, contornos_execucao, mutacao]),
    ("ArtCraft (fidelidade)", [artcraft]),
    ("Orçamento de RAM", [ram]),
    ("Instalador", [instalador]),
    ("Detecção", [deteccao]),
    ("Cadeia de software", [scorecard]),
    ("DNS", [dns]),
    ("Compatibilidade Windows", [wine]),
]


NOTAS = {
    "Travas e contornos": "A linha de mutação vem de `ferramentas/avaliacao/saida/mutacao.json`, que o Git ignora. Sem rodar `make avaliar`, ela aparece como sem dado.",
    "Orçamento de RAM": "PSS do usuário em contêiner Debian 13 arm64 com Xvfb, sem contar o Xvfb. A spec `estacao/edicoes-e-ambiente-grafico` cita LXQt entre 88 e 122 MiB; no arquivo, `lxqt` tem 37 MiB e `lxqtm` 88 MiB, e o arquivo não explica a diferença.",
}


def gerar(raiz):
    c = Ctx(raiz)
    versao = c.git("rev-parse", "--short", "HEAD") or "sem-git"
    L = ["# Placar do produto", "",
         "<!-- Gerado por `make placar` (ferramentas/avaliacao/placar/gerar.py). Não edite à mão. -->", "",
         "Cada linha vem de um arquivo de resultado do repositório. \"Sem dado\" quer dizer que o arquivo não existe ou está vazio. "
         "\"Sem meta definida\" quer dizer que nenhuma spec ou ADR fixa um número. A coluna Versão é o commit curto do repositório na hora da geração.",
         "Os números são das rodadas indicadas na coluna Data, em contêiner (Debian 13 arm64 com Xvfb) quando a origem é `lab/`; não são medições em máquina real.", ""]
    for titulo, cols in SECOES:
        L += [f"## {titulo}", ""]
        if titulo in NOTAS:
            L += [NOTAS[titulo], ""]
        L += ["| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |", "|---|---|---|---|---|---|"]
        for col in cols:
            for metrica, valor, meta, data, origem in col(c):
                cel = [x.replace("|", "\\|") for x in (metrica, valor, meta, data, f"`{origem}`", versao)]
                L.append("| " + " | ".join(cel) + " |")
        L.append("")
    return "\n".join(L) + "\n"


def normaliza(texto):
    return re.sub(r"\| [0-9a-f]{7,40}(?: \|)$|\| sem-git \|$", "| V |", texto, flags=re.M)


def main():
    ap = argparse.ArgumentParser()
    aqui = os.path.dirname(os.path.abspath(__file__))
    ap.add_argument("--raiz", default=os.path.abspath(os.path.join(aqui, "..", "..", "..")))
    ap.add_argument("--saida", default=None)
    ap.add_argument("--verificar", action="store_true")
    a = ap.parse_args()
    raiz = os.path.abspath(a.raiz)
    destino = a.saida or os.path.join(raiz, "docs", "PLACAR.md")
    texto = gerar(raiz)
    if a.verificar:
        if not os.path.isfile(destino):
            print(f"{destino} nao existe")
            return 1
        atual = open(destino, encoding="utf-8").read()
        if normaliza(atual).rstrip() != normaliza(texto).rstrip():
            print("docs/PLACAR.md esta desatualizado em relacao aos resultados")
            return 1
        print("docs/PLACAR.md em dia")
        return 0
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    with open(destino, "w", encoding="utf-8") as f:
        f.write(texto)
    print(f"gravado {os.path.relpath(destino, raiz) if destino.startswith(raiz) else destino}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
