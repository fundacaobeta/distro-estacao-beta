#!/usr/bin/env python3
"""Sorteio estratificado das ondas de homologacao por perfil de hardware.

Uso:
    python3 sortear_ondas.py ENTRADA_DIR --saida SAIDA_DIR --semente TEXTO
        [--ondas 50,250,1000,resto] [--dimensoes ram,cpu,disco,firmware]
        [--minimo-primeira-onda 1] [--regras regras.json]
        [--criterio-parada TEXTO] [--sem-validar]

Metodo (reproduzivel, independe da versao do Python):
  1. Cada maquina recebe a chave sha256("semente|id_maquina"). Dentro de cada
     estrato, a ordem crescente da chave e a ordem de sorteio.
  2. Cada onda tira, de cada estrato, as proximas maquinas dessa ordem. As ondas
     sao disjuntas.
  3. A cota de cada estrato numa onda e proporcional ao que resta nele (maior
     resto), com minimo por estrato na primeira onda (--minimo-primeira-onda).
     Estrato com menos maquinas que o minimo entra inteiro e e listado.
  4. "resto" e a ultima onda e leva todas as maquinas que sobraram.

Saidas em SAIDA_DIR: onda-NN.csv, plano.json (semente, parametros, digest do
inventario, contagem por estrato e onda) e cobertura.md.
O CSV nao tem serial, MAC nem hostname.
"""
import argparse
import hashlib
import json
import os
import sys
from collections import OrderedDict, defaultdict

import beta_inv as bi

COLUNAS_ONDA = ["onda", "id_maquina", "estrato", "fabricante", "modelo", "ram_nominal_gb", "cpu_nivel",
                "disco_tipo", "firmware", "tpm", "gpu_classe", "edicao_sugerida"]


def chave(semente, mid):
    return hashlib.sha256(("%s|%s" % (semente, mid)).encode("utf-8")).hexdigest()


def alocar(tamanho, restante, minimos):
    """Distribui `tamanho` vagas entre estratos. restante: {estrato: n disponivel}.

    Retorna {estrato: vagas}. Maior resto, desempate por nome do estrato."""
    aloc = {e: min(minimos.get(e, 0), n) for e, n in restante.items()}
    usado = sum(aloc.values())
    if usado > tamanho:
        raise ValueError("onda de %d maquinas nao comporta o minimo de %d (estratos: %d)" %
                         (tamanho, usado, len(restante)))
    sobra = tamanho - usado
    livre = {e: restante[e] - aloc[e] for e in restante}
    while sobra > 0:
        abertos = {e: restante[e] for e in restante if livre[e] > 0}
        if not abertos:
            break
        soma = float(sum(abertos.values()))
        cotas = {e: sobra * n / soma for e, n in abertos.items()}
        base = {e: min(int(cotas[e]), livre[e]) for e in abertos}
        resto = sobra - sum(base.values())
        ordem = sorted(abertos, key=lambda e: (-(cotas[e] - int(cotas[e])), e))
        for e in ordem:
            if resto <= 0:
                break
            if base[e] < livre[e]:
                base[e] += 1
                resto -= 1
        passou = sum(base.values())
        if passou == 0:
            break
        for e, v in base.items():
            aloc[e] += v
            livre[e] -= v
        sobra -= passou
    return aloc


def parse_ondas(texto):
    tams = []
    for parte in texto.split(","):
        parte = parte.strip().lower()
        if parte == "resto":
            tams.append("resto")
        else:
            n = int(parte)
            if n <= 0:
                raise ValueError("tamanho de onda deve ser positivo: %s" % parte)
            tams.append(n)
    if "resto" in tams and tams[-1] != "resto":
        raise ValueError("'resto' so pode ser a ultima onda")
    return tams


def sortear(attrs, tamanhos, dimensoes, semente, minimo_primeira=1):
    """Devolve (ondas, estratos). ondas: lista de listas de (attrs, estrato)."""
    attr_dim = [bi.DIMENSOES[d] for d in dimensoes]
    por_estrato = defaultdict(list)
    for a in attrs:
        est = "/".join("%s=%s" % (d, a[k]) for d, k in zip(dimensoes, attr_dim))
        por_estrato[est].append(a)
    for est in por_estrato:
        por_estrato[est].sort(key=lambda a: chave(semente, a["id_maquina"]))
    populacao = {e: len(v) for e, v in por_estrato.items()}
    cursor = {e: 0 for e in por_estrato}
    ondas = []
    for i, tam in enumerate(tamanhos):
        restante = {e: populacao[e] - cursor[e] for e in por_estrato if populacao[e] - cursor[e] > 0}
        total_rest = sum(restante.values())
        if tam == "resto":
            tam = total_rest
        tam = min(tam, total_rest)
        minimos = {e: minimo_primeira for e in restante} if i == 0 else {}
        aloc = alocar(tam, restante, minimos)
        onda = []
        for e in sorted(aloc):
            n = aloc[e]
            for a in por_estrato[e][cursor[e]:cursor[e] + n]:
                onda.append((a, e))
            cursor[e] += n
        ondas.append(onda)
    return ondas, populacao


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("entrada")
    ap.add_argument("--saida", required=True)
    ap.add_argument("--semente", required=True, help="texto ou numero; fica registrada em plano.json")
    ap.add_argument("--ondas", default="50,250,1000,resto")
    ap.add_argument("--dimensoes", default="ram,cpu,disco,firmware",
                    help="lista separada por virgula de: %s" % ",".join(bi.DIMENSOES))
    ap.add_argument("--minimo-primeira-onda", type=int, default=1,
                    help="minimo de maquinas por estrato na onda 1 (padrao 1)")
    ap.add_argument("--regras")
    ap.add_argument("--criterio-parada", default="a definir pelo dono [humano]")
    ap.add_argument("--criterio-avanco", default="a definir pelo dono [humano]")
    ap.add_argument("--sem-validar", action="store_true")
    a = ap.parse_args(argv)

    dims = [d.strip() for d in a.dimensoes.split(",") if d.strip()]
    for d in dims:
        if d not in bi.DIMENSOES:
            print("dimensao desconhecida: %s (validas: %s)" % (d, ", ".join(bi.DIMENSOES)), file=sys.stderr)
            return 2
    try:
        tamanhos = parse_ondas(a.ondas)
    except ValueError as exc:
        print("--ondas invalido: %s" % exc, file=sys.stderr)
        return 2
    if not os.path.isdir(a.entrada):
        print("entrada nao e diretorio: %s" % a.entrada, file=sys.stderr)
        return 2

    regras = bi.carregar_regras(a.regras)
    registros, rejeitados, duplicados = bi.carregar_diretorio(a.entrada, validar=not a.sem_validar)
    if not registros:
        print("nenhum inventario valido em %s" % a.entrada, file=sys.stderr)
        return 1
    attrs = [bi.atributos(r, regras) for r in registros]
    try:
        ondas, populacao = sortear(attrs, tamanhos, dims, a.semente, a.minimo_primeira_onda)
    except ValueError as exc:
        print("erro: %s" % exc, file=sys.stderr)
        return 1

    os.makedirs(a.saida, exist_ok=True)
    por_onda_estrato = []
    for i, onda in enumerate(ondas, 1):
        linhas = []
        cont = defaultdict(int)
        for at, est in onda:
            cont[est] += 1
            l = dict(at)
            l.update({"onda": i, "estrato": est})
            linhas.append(l)
        bi.escrever_csv(os.path.join(a.saida, "onda-%02d.csv" % i), linhas, COLUNAS_ONDA)
        por_onda_estrato.append(dict(cont))

    abaixo_min = sorted(e for e, n in populacao.items() if n < a.minimo_primeira_onda)
    sem_onda1 = sorted(e for e in populacao if por_onda_estrato[0].get(e, 0) == 0 and e not in abaixo_min)
    plano = OrderedDict([
        ("esquema", "beta.inventario.plano-ondas/v1"),
        ("semente", a.semente),
        ("metodo", "ordem por sha256(semente|id_maquina) dentro de cada estrato; cota por maior resto"),
        ("dimensoes", dims),
        ("regras_ram", {"tolerancia": regras["ram_tolerancia"], "estratos_ram_gb": regras["estratos_ram_gb"]}),
        ("minimo_primeira_onda", a.minimo_primeira_onda),
        ("criterio_avanco", a.criterio_avanco),
        ("criterio_parada", a.criterio_parada),
        ("maquinas", len(attrs)),
        ("digest_inventario_sha256", bi.resumo_digest([x["id_maquina"] for x in attrs])),
        ("estratos", OrderedDict((e, populacao[e]) for e in sorted(populacao))),
        ("estratos_abaixo_do_minimo", abaixo_min),
        ("estratos_sem_maquina_na_onda_1", sem_onda1),
        ("ondas", [OrderedDict([("onda", i + 1), ("tamanho", len(o)),
                                ("por_estrato", OrderedDict(sorted(por_onda_estrato[i].items())))])
                   for i, o in enumerate(ondas)]),
    ])
    with open(os.path.join(a.saida, "plano.json"), "w", encoding="utf-8") as f:
        json.dump(plano, f, ensure_ascii=False, indent=2)
    with open(os.path.join(a.saida, "cobertura.md"), "w", encoding="utf-8") as f:
        f.write(cobertura_md(plano, por_onda_estrato))
    print("%d maquinas, %d estratos, ondas %s; semente %r; saida em %s" %
          (len(attrs), len(populacao), [len(o) for o in ondas], a.semente, a.saida))
    if sem_onda1:
        print("AVISO: estratos sem maquina na onda 1: %s" % ", ".join(sem_onda1), file=sys.stderr)
        return 1
    return 0


def cobertura_md(plano, por_onda_estrato):
    n_ondas = len(por_onda_estrato)
    L = ["# Cobertura dos estratos nas ondas", ""]
    L.append("Semente registrada: `%s`. Inventario: %d maquinas, digest `%s`." %
             (plano["semente"], plano["maquinas"], plano["digest_inventario_sha256"][:16]))
    L.append("Dimensoes: %s. Minimo por estrato na onda 1: %d." % (", ".join(plano["dimensoes"]), plano["minimo_primeira_onda"]))
    L.append("Criterio de avanco: %s. Criterio de parada: %s." % (plano["criterio_avanco"], plano["criterio_parada"]))
    L.append("")
    cab = "| Estrato | Maquinas | " + " | ".join("Onda %d" % (i + 1) for i in range(n_ondas)) + " | Cobertura acumulada |"
    L.append(cab)
    L.append("|---|---:|" + "---:|" * n_ondas + "---:|")
    for e, pop in plano["estratos"].items():
        cels = [por_onda_estrato[i].get(e, 0) for i in range(n_ondas)]
        cum = sum(cels)
        L.append("| `%s` | %d | %s | %s%% |" % (e, pop, " | ".join(str(c) for c in cels),
                                                 ("%.1f" % (100.0 * cum / pop)).replace(".", ",")))
    L.append("")
    L.append("| Onda | Tamanho | Estratos presentes | Estratos do inventario |")
    L.append("|---:|---:|---:|---:|")
    for o in plano["ondas"]:
        L.append("| %d | %d | %d | %d |" % (o["onda"], o["tamanho"], len(o["por_estrato"]), len(plano["estratos"])))
    L.append("")
    if plano["estratos_abaixo_do_minimo"]:
        L.append("Estratos com menos maquinas que o minimo da onda 1 (entram inteiros, excecao declarada): %s." %
                 ", ".join("`%s`" % e for e in plano["estratos_abaixo_do_minimo"]))
    if plano["estratos_sem_maquina_na_onda_1"]:
        L.append("**Estratos sem maquina na onda 1: %s.**" % ", ".join(plano["estratos_sem_maquina_na_onda_1"]))
    else:
        L.append("Todo estrato do inventario tem pelo menos uma maquina na onda 1 (ou esta na excecao acima).")
    L.append("")
    return "\n".join(L)


if __name__ == "__main__":
    sys.exit(main())
