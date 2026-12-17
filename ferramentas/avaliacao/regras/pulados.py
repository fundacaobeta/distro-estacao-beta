#!/usr/bin/env python3
"""Conta testes ok, com falha e pulados por testar.sh e compara com a linha de base (R3, CA3).

O ci/testar.sh chama `--registrar` depois de cada script, passando a saída capturada. A comparação
(`--comparar`, padrão) falha se os pulados de um script subirem acima de base/pulados.json.
`--atualizar-base` regrava a base a partir da última medição. Só biblioteca padrão, sem rede.

Formas reconhecidas na saída, nesta ordem de preferência:
  1. linhas `RESUMO ok=N falhou=N pulado=N` (soma todas, e só elas valem se existirem);
  2. unittest: `Ran N tests`, `OK (skipped=K)`, `FAILED (failures=F, errors=E, skipped=K)`;
  3. cargo test: `test result: ok. N passed; F failed; I ignored`;
  3b. node --test: `ℹ pass N`, `ℹ fail N`, `ℹ skipped N`;
  4. marcadores de linha: `ok`/`OK` no início ou `...: ok` no fim (ok), `FALHA`/`FAIL`/`nok` no início (falhou);
  5. mensagens de pulo: `pulado`, `pulados`, `pulou`, `BETA_COM_DOCKER=1` (um pulado por linha).
As formas 2 a 5 se somam. Linhas de AVISO e o detalhe `... skipped 'motivo'` do unittest não contam em 5.
"""
import argparse
import json
import os
import re
import sys

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SAIDA = os.path.join(RAIZ, "ferramentas/avaliacao/saida/pulados.json")
BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "base/pulados.json")

RE_RESUMO = re.compile(r"^RESUMO\s+(?=.*\bok=\d)(?=.*\bfalhou=\d)(?=.*\bpulado=\d)(.*)$")
RE_CAMPO = re.compile(r"\b(ok|falhou|pulado)=(\d+)")
RE_RAN = re.compile(r"^Ran (\d+) tests? in ")
RE_UNIT_FIM = re.compile(r"^(OK|FAILED)\s*\((.*)\)\s*$")
RE_CARGO = re.compile(r"^test result: \w+\. (\d+) passed; (\d+) failed; (\d+) ignored")
RE_OK = re.compile(r"^(ok|OK)\b(?!\s*\()|:\s*(verificacao |verificação )?ok\s*$")
RE_NODE = re.compile(r"^ℹ (pass|fail|skipped|todo|cancelled) (\d+)\s*$")
RE_FALHA = re.compile(r"^(FALHA|FAIL|nok|NOK)\b")
RE_PULO = re.compile(r"pulad[oa]s?\b|pulou\b|BETA_COM_DOCKER=1", re.I)


def contar(texto):
    """Devolve (ok, falhou, pulado, fonte) a partir da saída de um testar.sh."""
    linhas = texto.splitlines()
    resumos = [m for m in (RE_RESUMO.match(l.strip()) for l in linhas) if m]
    if resumos:
        tot = {"ok": 0, "falhou": 0, "pulado": 0}
        for m in resumos:
            for k, v in RE_CAMPO.findall(m.group(1)):
                tot[k] += int(v)
        return tot["ok"], tot["falhou"], tot["pulado"], "RESUMO"

    ok = falhou = pulado = 0
    fontes = set()
    ran_pendente = 0
    for l in linhas:
        s = l.strip()
        m = RE_RAN.match(s)
        if m:
            ran_pendente += int(m.group(1))
            fontes.add("unittest")
            continue
        m = RE_UNIT_FIM.match(s)
        if m:
            campos = dict((k, int(v)) for k, v in re.findall(r"(\w+)=(\d+)", m.group(2)))
            f = campos.get("failures", 0) + campos.get("errors", 0)
            p = campos.get("skipped", 0)
            falhou += f
            pulado += p
            ok += max(ran_pendente - f - p, 0)
            ran_pendente = 0
            continue
        m = RE_CARGO.match(s)
        if m:
            ok += int(m.group(1))
            falhou += int(m.group(2))
            pulado += int(m.group(3))
            fontes.add("cargo")
            continue
        m = RE_NODE.match(s)
        if m:
            n = int(m.group(2))
            if m.group(1) == "pass":
                ok += n
            elif m.group(1) in ("fail", "cancelled"):
                falhou += n
            else:
                pulado += n
            fontes.add("node")
            continue
        if RE_OK.search(s) and s != "OK":
            ok += 1
            fontes.add("marcadores")
            continue
        if RE_FALHA.match(s):
            falhou += 1
            fontes.add("marcadores")
            continue
        if RE_PULO.search(s) and "AVISO" not in s and "... skipped" not in s and "skipped=" not in s:
            pulado += 1
            fontes.add("mensagens")
    ok += ran_pendente  # unittest sem linha final reconhecida
    return ok, falhou, pulado, "+".join(sorted(fontes)) or "nada reconhecido"


def ler_json(caminho, padrao):
    try:
        with open(caminho, encoding="utf-8") as f:
            return json.load(f)
    except FileNotFoundError:
        return padrao


def gravar_json(caminho, dados):
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    tmp = caminho + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(dados, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")
    os.replace(tmp, caminho)


def registrar(a):
    with open(a.arquivo, encoding="utf-8", errors="replace") as f:
        ok, falhou, pulado, fonte = contar(f.read())
    dados = ler_json(a.saida, {"scripts": {}})
    chave = f"{a.area}|{a.comando}"
    dados.setdefault("scripts", {})[chave] = {
        "area": a.area, "comando": a.comando, "rc": a.rc, "ok": ok, "falhou": falhou, "pulado": pulado, "fonte": fonte,
    }
    gravar_json(a.saida, dados)
    print(f"==> [{a.area}] contagem: ok={ok} falhou={falhou} pulado={pulado} (rc={a.rc}, fonte: {fonte})")
    return 0


def por_area(scripts):
    tot = {}
    for r in scripts.values():
        t = tot.setdefault(r["area"], {"ok": 0, "falhou": 0, "pulado": 0})
        for k in t:
            t[k] += r[k]
    return tot


def comparar(a):
    medido = ler_json(a.saida, None)
    if not medido or not medido.get("scripts"):
        print(f"aviso    pulados: sem medicao em {os.path.relpath(a.saida, RAIZ)}. Rode `make test` antes (o ci/testar.sh grava).")
        return 0
    base = ler_json(a.base, {"scripts": {}}).get("scripts", {})
    scripts = medido["scripts"]
    sobem, caem, novos = [], [], []
    for chave, r in sorted(scripts.items()):
        b = base.get(chave)
        if b is None:
            if r["pulado"] > 0:
                novos.append((chave, r["pulado"]))
            continue
        if r["pulado"] > b["pulado"]:
            sobem.append((chave, b["pulado"], r["pulado"]))
        elif r["pulado"] < b["pulado"]:
            caem.append((chave, b["pulado"], r["pulado"]))
    for area, t in sorted(por_area(scripts).items()):
        b_area = por_area({k: v for k, v in base.items() if v["area"] == area})
        b_p = b_area.get(area, {}).get("pulado", 0)
        print(f"area {area}: ok={t['ok']} falhou={t['falhou']} pulado={t['pulado']} (base: pulado={b_p})")
    for chave, de, para in sobem:
        print(f"BLOQUEIA pulados: {chave} subiu de {de} para {para}. Corrija o teste ou rode --atualizar-base no mesmo PR, com justificativa.")
    for chave, n in novos:
        print(f"BLOQUEIA pulados: {chave} nao esta na base e tem {n} pulado(s). Rode --atualizar-base no mesmo PR.")
    for chave, de, para in caem:
        print(f"aviso    pulados: {chave} caiu de {de} para {para}. Rode --atualizar-base para travar o ganho.")
    for chave, r in sorted(scripts.items()):
        if r["falhou"] or r["rc"]:
            print(f"aviso    pulados: {chave} terminou com rc={r['rc']} e falhou={r['falhou']} (contagem pode estar incompleta)")
    ausentes = sorted(set(base) - set(scripts))
    if ausentes:
        print(f"aviso    pulados: {len(ausentes)} script(s) da base sem medicao nesta execucao (areas nao rodadas)")
    print(f"RESUMO pulados bloqueiam={len(sobem) + len(novos)} avisos={len(caem)} scripts={len(scripts)}")
    return 1 if sobem or novos else 0


def atualizar_base(a):
    medido = ler_json(a.saida, None)
    if not medido or not medido.get("scripts"):
        print("erro: sem medicao para gravar. Rode `make test` antes.", file=sys.stderr)
        return 1
    base = ler_json(a.base, {"versao": 1, "scripts": {}})
    for chave, r in medido["scripts"].items():
        base["scripts"][chave] = {k: r[k] for k in ("area", "comando", "ok", "falhou", "pulado")}
    base["versao"] = 1
    gravar_json(a.base, base)
    print(f"base atualizada: {os.path.relpath(a.base, RAIZ)} ({len(base['scripts'])} scripts)")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    modo = ap.add_mutually_exclusive_group()
    modo.add_argument("--registrar", action="store_true", help="grava a contagem de uma execucao (usado pelo ci/testar.sh)")
    modo.add_argument("--comparar", action="store_true", help="compara a medicao com a base (padrao)")
    modo.add_argument("--atualizar-base", action="store_true", help="regrava a base com a ultima medicao")
    modo.add_argument("--zerar", action="store_true", help="esvazia a medicao antes de uma rodada completa")
    ap.add_argument("--area")
    ap.add_argument("--comando")
    ap.add_argument("--rc", type=int, default=0)
    ap.add_argument("--arquivo", help="saida capturada do script")
    ap.add_argument("--saida", default=SAIDA)
    ap.add_argument("--base", default=BASE)
    a = ap.parse_args(argv)
    if a.registrar:
        if not (a.area and a.comando and a.arquivo):
            ap.error("--registrar exige --area, --comando e --arquivo")
        return registrar(a)
    if a.zerar:
        gravar_json(a.saida, {"scripts": {}})
        return 0
    if a.atualizar_base:
        return atualizar_base(a)
    return comparar(a)


if __name__ == "__main__":
    sys.exit(main())
