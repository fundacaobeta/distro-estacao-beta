#!/usr/bin/env python3
"""Consolida os JSON beta.inventario/v1 em CSV e relatorio.

Uso:
    python3 consolidar.py ENTRADA_DIR --saida SAIDA_DIR [--regras regras.json]
                          [--limite-pct 10] [--sem-validar]

Gera em SAIDA_DIR:
    maquinas.csv   uma linha por maquina (sem serial, MAC ou hostname)
    resumo.json    todos os numeros do relatorio, para outras ferramentas
    relatorio.md   percentuais por nivel x86-64, faixa de RAM, disco, firmware,
                   TPM, edicao sugerida e a regra de decisao da base (#53)

Arquivos fora do esquema sao listados e nao entram nas contas.
"""
import argparse
import json
import os
import sys
from collections import Counter, OrderedDict

import beta_inv as bi

NIVEIS_ROTULO = OrderedDict([
    (0, "sem 64 bits"), (1, "x86-64-v1"), (2, "x86-64-v2"), (3, "x86-64-v3"),
    (4, "x86-64-v4"), (None, "desconhecido"),
])


def pct(parte, total):
    return round(100.0 * parte / total, 2) if total else 0.0


def distribuicao(valores, ordem=None):
    c = Counter(valores)
    total = sum(c.values())
    chaves = list(ordem) if ordem else sorted(c, key=lambda k: (-c[k], str(k)))
    for k in c:
        if k not in chaves:
            chaves.append(k)
    return OrderedDict((str(k), {"n": c.get(k, 0), "pct": pct(c.get(k, 0), total)}) for k in chaves)


def decisao_base(attrs, regras, limite_pct=None):
    """Regra da #53 / estacao/base-e-build CA8, parametrizada.

    (a) mais de limite_pct% do parque com CPU abaixo do nivel minimo (v2) OU RAM
        abaixo do minimo (4 GB): Debian lidera a Lite; a pergunta vira "uma ou duas bases".
    (b) caso contrario: o imutavel que passar nos criterios do laboratorio lidera Lite e Comum.
    (c) se nenhum imutavel passar no laboratorio: Debian com ABRoot como segunda trilha.
        O inventario NAO decide (b) contra (c): isso e do laboratorio.
    """
    p = regras["decisao_base"]
    limite = p["limite_pct"] if limite_pct is None else limite_pct
    niv_min, ram_min = p["nivel_cpu_minimo"], p["ram_minima_gb"]
    total = len(attrs)
    conhecidos = [a for a in attrs if a["cpu_nivel"] is not None and a["ram_nominal_gb"] is not None]
    n_cpu_baixa = sum(1 for a in conhecidos if a["cpu_nivel"] < niv_min)
    n_ram_baixa = sum(1 for a in conhecidos if a["ram_nominal_gb"] < ram_min)
    n_uniao = sum(1 for a in conhecidos if a["cpu_nivel"] < niv_min or a["ram_nominal_gb"] < ram_min)
    desconhecidos = total - len(conhecidos)
    pct_uniao = pct(n_uniao, len(conhecidos))
    ramo_a = pct_uniao > limite
    # pior caso: todo desconhecido conta como abaixo do piso; melhor caso: nenhum conta.
    pior = pct(n_uniao + desconhecidos, total)
    melhor = pct(n_uniao, total)
    robusta = not ((pior > limite) != (melhor > limite))
    if ramo_a:
        texto = ("Ramo (a): mais de %.4g%% do parque tem CPU abaixo de x86-64-v%d ou menos de %d GB de RAM. "
                 "O Debian lidera a edicao Lite e a pergunta passa a ser 'uma ou duas bases'." % (limite, niv_min, ram_min))
        ramo = "a"
    else:
        texto = ("Ramo (b): no maximo %.4g%% do parque esta abaixo do piso (v%d e %d GB). Um imutavel que passe nos "
                 "criterios do laboratorio lidera Lite e Comum, com o Debian como fallback. Se nenhum imutavel passar, "
                 "vale o ramo (c): Debian com ABRoot como segunda trilha. Essa escolha e do laboratorio, nao do inventario."
                 % (limite, niv_min, ram_min))
        ramo = "b"
    return OrderedDict([
        ("ramo", ramo), ("texto", texto),
        ("parametros", {"limite_pct": limite, "nivel_cpu_minimo": niv_min, "ram_minima_gb": ram_min}),
        ("maquinas_total", total), ("maquinas_com_dados", len(conhecidos)), ("desconhecidos", desconhecidos),
        ("cpu_abaixo_v%d" % niv_min, {"n": n_cpu_baixa, "pct": pct(n_cpu_baixa, len(conhecidos))}),
        ("ram_abaixo_%dgb" % ram_min, {"n": n_ram_baixa, "pct": pct(n_ram_baixa, len(conhecidos))}),
        ("cpu_ou_ram_abaixo", {"n": n_uniao, "pct": pct_uniao}),
        ("pior_caso_pct", pior), ("melhor_caso_pct", melhor),
        ("decisao_robusta_aos_desconhecidos", robusta),
    ])


def montar_resumo(registros, attrs, regras, limite_pct=None):
    total = len(attrs)
    rotulos_ram = bi.rotulos_faixa(regras["faixas_ram_gb"]) + ["desconhecido"]
    niveis = [a["cpu_nivel"] for a in attrs]
    nivel_dist = OrderedDict()
    for k, rot in NIVEIS_ROTULO.items():
        n = sum(1 for v in niveis if v == k)
        nivel_dist[rot] = {"n": n, "pct": pct(n, total)}
    # acumulado: maquinas que suportam pelo menos cada nivel
    suporta = OrderedDict()
    for lim in (1, 2, 3, 4):
        n = sum(1 for v in niveis if v is not None and v >= lim)
        suporta["x86-64-v%d ou mais" % lim] = {"n": n, "pct": pct(n, total)}
    avisos = Counter(av for r in registros for av in (r.get("avisos") or []))
    return OrderedDict([
        ("esquema_resumo", "beta.inventario.resumo/v1"),
        ("maquinas", total),
        ("regras", regras),
        ("nivel_x86_64", nivel_dist),
        ("nivel_x86_64_acumulado", suporta),
        ("ram_faixa", distribuicao([a["ram_faixa"] for a in attrs], rotulos_ram)),
        ("ram_nominal_gb", distribuicao([a["ram_nominal_gb"] for a in attrs],
                                        sorted({a["ram_nominal_gb"] for a in attrs if a["ram_nominal_gb"] is not None}))),
        ("disco", distribuicao([a["disco_tipo"] for a in attrs], ["ssd", "hdd", "desconhecido"])),
        ("firmware", distribuicao([a["firmware"] for a in attrs], ["UEFI", "BIOS", "desconhecido"])),
        ("secure_boot", distribuicao([a["secure_boot"] for a in attrs], ["sim", "nao", "desconhecido"])),
        ("tpm", distribuicao([a["tpm"] for a in attrs], ["2.0", "1.2", "ausente", "desconhecido"])),
        ("gpu", distribuicao([a["gpu_classe"] for a in attrs])),
        ("so_familia", distribuicao([a["so_familia"] for a in attrs])),
        ("so_nome", distribuicao([a["so_nome"] for a in attrs])),
        ("edicao_sugerida", distribuicao([a["edicao_sugerida"] for a in attrs],
                                         ["Comum", "Lite", "Nao_suportada", "Indefinida"])),
        ("ram_faixa_por_nivel_cpu", cruzamento(attrs, "cpu_estrato", "ram_faixa")),
        ("disco_por_ram_estrato", cruzamento(attrs, "ram_estrato", "disco_tipo")),
        ("decisao_base", decisao_base(attrs, regras, limite_pct)),
        ("avisos_por_tipo", OrderedDict(sorted(avisos.items()))),
    ])


def cruzamento(attrs, linha, coluna):
    c = Counter((a[linha], a[coluna]) for a in attrs)
    linhas = sorted({k[0] for k in c})
    cols = sorted({k[1] for k in c})
    return OrderedDict((l, OrderedDict((col, c.get((l, col), 0)) for col in cols)) for l in linhas)


def tabela_md(titulo, dist):
    linhas = ["### %s" % titulo, "", "| Valor | Maquinas | % |", "|---|---:|---:|"]
    for k, v in dist.items():
        linhas.append("| %s | %d | %s |" % (k, v["n"], ("%.2f" % v["pct"]).replace(".", ",")))
    linhas.append("")
    return "\n".join(linhas)


def relatorio_md(resumo, rejeitados, duplicados, entrada):
    d = resumo["decisao_base"]
    L = []
    L.append("# Relatorio do inventario de hardware")
    L.append("")
    L.append("Universo: **%d maquinas** validas em `%s`. Esquema beta.inventario/v1." % (resumo["maquinas"], entrada))
    L.append("Arquivos rejeitados (fora do esquema ou ilegiveis): %d. Ids repetidos (ficou a coleta mais nova): %d." %
             (len(rejeitados), len(duplicados)))
    L.append("")
    L.append("## Regra de decisao da base (#53)")
    L.append("")
    L.append("**%s**" % d["texto"])
    L.append("")
    p = d["parametros"]
    L.append("| Medida | Maquinas | % do parque com dados |")
    L.append("|---|---:|---:|")
    L.append("| CPU abaixo de x86-64-v%d | %d | %s |" % (p["nivel_cpu_minimo"], d["cpu_abaixo_v%d" % p["nivel_cpu_minimo"]]["n"],
             ("%.2f" % d["cpu_abaixo_v%d" % p["nivel_cpu_minimo"]]["pct"]).replace(".", ",")))
    L.append("| RAM abaixo de %d GB | %d | %s |" % (p["ram_minima_gb"], d["ram_abaixo_%dgb" % p["ram_minima_gb"]]["n"],
             ("%.2f" % d["ram_abaixo_%dgb" % p["ram_minima_gb"]]["pct"]).replace(".", ",")))
    L.append("| CPU ou RAM abaixo do piso (uniao) | %d | %s |" % (d["cpu_ou_ram_abaixo"]["n"], ("%.2f" % d["cpu_ou_ram_abaixo"]["pct"]).replace(".", ",")))
    L.append("")
    L.append("Limite da regra: %s%% (proposta da #53, ainda sem confirmacao do dono [humano])." % ("%.4g" % p["limite_pct"]))
    L.append("Maquinas sem nivel de CPU ou sem RAM: %d de %d. Pior caso (todas abaixo do piso): %s%%. Melhor caso (nenhuma abaixo): %s%%. "
             "A decisao %s." % (d["desconhecidos"], d["maquinas_total"], ("%.2f" % d["pior_caso_pct"]).replace(".", ","),
                                ("%.2f" % d["melhor_caso_pct"]).replace(".", ","),
                                "nao muda com os desconhecidos" if d["decisao_robusta_aos_desconhecidos"]
                                else "MUDA conforme os desconhecidos; recolete essas maquinas antes de decidir"))
    L.append("")
    L.append("## Distribuicoes")
    L.append("")
    L.append(tabela_md("Nivel x86-64 (maior nivel suportado)", resumo["nivel_x86_64"]))
    L.append(tabela_md("Acumulado por nivel", resumo["nivel_x86_64_acumulado"]))
    L.append("RAM: tamanho nominal = maior tamanho padrao que a RAM medida alcanca com tolerancia de %s (a RAM visivel "
             "ao sistema fica abaixo da instalada)." % resumo["regras"]["ram_tolerancia"])
    L.append("")
    L.append(tabela_md("Faixa de RAM (GB nominais)", resumo["ram_faixa"]))
    L.append(tabela_md("RAM nominal", resumo["ram_nominal_gb"]))
    L.append(tabela_md("Disco (SSD se houver algum SSD interno)", resumo["disco"]))
    L.append(tabela_md("Firmware", resumo["firmware"]))
    L.append(tabela_md("Secure Boot", resumo["secure_boot"]))
    L.append(tabela_md("TPM", resumo["tpm"]))
    L.append(tabela_md("GPU", resumo["gpu"]))
    L.append(tabela_md("Sistema operacional (familia)", resumo["so_familia"]))
    L.append("## Edicao sugerida")
    L.append("")
    e = resumo["regras"]["edicoes"]
    L.append("Regra: RAM nominal >= %d GB e CPU >= v%d para a Lite; RAM nominal >= %d GB e CPU >= v%d%s para a Comum. "
             "A Escolar depende do uso e nao e inferida. Parametros em `regras.json`." %
             (e["ram_min_lite_gb"], e["nivel_cpu_min_lite"], e["ram_min_comum_gb"], e["nivel_cpu_min_comum"],
              " e SSD" if e["comum_exige_ssd"] else ""))
    L.append("")
    L.append(tabela_md("Edicao", resumo["edicao_sugerida"]))
    L.append("## Cruzamentos")
    L.append("")
    for titulo, chave in (("Faixa de RAM por nivel de CPU", "ram_faixa_por_nivel_cpu"), ("Disco por estrato de RAM", "disco_por_ram_estrato")):
        cruz = resumo[chave]
        cols = list(next(iter(cruz.values())).keys()) if cruz else []
        L.append("### %s" % titulo)
        L.append("")
        L.append("| | " + " | ".join(cols) + " |")
        L.append("|---|" + "---:|" * len(cols))
        for lin, vals in cruz.items():
            L.append("| %s | " % lin + " | ".join(str(vals[c]) for c in cols) + " |")
        L.append("")
    if resumo["avisos_por_tipo"]:
        L.append("## Avisos dos coletores")
        L.append("")
        for k, v in resumo["avisos_por_tipo"].items():
            L.append("- `%s`: %d" % (k, v))
        L.append("")
    if rejeitados:
        L.append("## Arquivos rejeitados")
        L.append("")
        for caminho, erros in rejeitados[:50]:
            L.append("- `%s`: %s" % (os.path.basename(caminho), "; ".join(erros[:2])))
        L.append("")
    L.append("## Limites desta leitura")
    L.append("")
    L.append("- O inventario mede as maquinas que rodaram o coletor; parque nao coletado fica fora e o relatorio nao o estima.")
    L.append("- Nivel x86-64 no Windows vem de IsProcessorFeaturePresent; v3 e v4 sao aproximacoes por AVX2 e AVX-512F (ver README).")
    L.append("- Disco 'desconhecido' ocorre quando o Windows nao informa o tipo e o modelo nao indica SSD.")
    L.append("")
    return "\n".join(L)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("entrada", help="diretorio com os JSON (busca recursiva)")
    ap.add_argument("--saida", required=True, help="diretorio de saida (criado se nao existir)")
    ap.add_argument("--regras", help="regras.json alternativo (chaves ausentes usam o padrao)")
    ap.add_argument("--limite-pct", type=float, help="sobrepoe decisao_base.limite_pct")
    ap.add_argument("--sem-validar", action="store_true", help="nao valida contra o esquema")
    a = ap.parse_args(argv)

    if not os.path.isdir(a.entrada):
        print("entrada nao e diretorio: %s" % a.entrada, file=sys.stderr)
        return 2
    regras = bi.carregar_regras(a.regras)
    registros, rejeitados, duplicados = bi.carregar_diretorio(a.entrada, validar=not a.sem_validar)
    if not registros:
        print("nenhum inventario valido em %s (%d rejeitados)" % (a.entrada, len(rejeitados)), file=sys.stderr)
        return 1
    attrs = [bi.atributos(r, regras) for r in registros]
    resumo = montar_resumo(registros, attrs, regras, a.limite_pct)
    resumo["rejeitados"] = len(rejeitados)
    resumo["ids_repetidos"] = len(duplicados)

    os.makedirs(a.saida, exist_ok=True)
    bi.escrever_csv(os.path.join(a.saida, "maquinas.csv"), attrs, bi.COLUNAS_CSV)
    with open(os.path.join(a.saida, "resumo.json"), "w", encoding="utf-8") as f:
        json.dump(resumo, f, ensure_ascii=False, indent=2)
    with open(os.path.join(a.saida, "relatorio.md"), "w", encoding="utf-8") as f:
        f.write(relatorio_md(resumo, rejeitados, duplicados, a.entrada))
    d = resumo["decisao_base"]
    print("%d maquinas; CPU ou RAM abaixo do piso: %.2f%%; ramo (%s). Saida em %s" %
          (len(attrs), d["cpu_ou_ram_abaixo"]["pct"], d["ramo"], a.saida))
    return 0


if __name__ == "__main__":
    sys.exit(main())
