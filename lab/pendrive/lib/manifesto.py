#!/usr/bin/env python3
"""Manifesto beta.pendrive/v1: gerar, validar, listar e dimensionar (so biblioteca padrao do Python 3).

  manifesto.py meta  --id ID --base B --edicao E --arquivo F [--formato-live] [--partes-dir D] ...  -> JSON de um ativo
  manifesto.py gerar --versao V --commit C --bancada-commit C --live LIVE.meta.json IMG.meta.json... > manifesto.json
  manifesto.py validar MANIFESTO.json [--pasta DIR]          # esquema (e arquivos/hashes, se --pasta)
  manifesto.py lista MANIFESTO.json                          # TSV: id base edicao arquivo tamanho sha256 virtual partes
  manifesto.py selecionar MANIFESTO.json --capacidade-bytes N [--perfil auto|lite|todas]
  manifesto.py minimo MANIFESTO.json [--ids a,b]              # bytes minimos do pendrive
  manifesto.py layout MANIFESTO.json --capacidade-bytes N --ids a,b,c   # JSON com tamanhos das 3 particoes
  manifesto.py capacidade [MANIFESTO.json]                   # tabela 32 e 64 GB (usa estimativas se nao houver manifesto)
"""
import hashlib
import json
import os
import re
import sys

MIB = 1024 * 1024
GIB = 1024 * MIB
RESERVA_RESULTADOS = int(os.environ.get("BETA_PENDRIVE_RESERVA_MIB", 4096)) * MIB   # minimo para resultados, logs e discos de escrita das VMs (a variavel e so para teste)
FOLGA_IMAGENS = int(os.environ.get("BETA_PENDRIVE_FOLGA_MIB", 256)) * MIB         # folga do sistema de arquivos da particao de imagens
PERFIS_NOMINAIS = {"32 GB": 30 * 10**9, "64 GB": 60 * 10**9}   # uso planejado, abaixo do nominal (pendrives rendem menos)
ORDEM = ["debian-lite", "fedora-bootc-lite", "alma-atomic-lite", "debian-comum", "fedora-bootc-comum", "alma-atomic-comum"]

# Estimativas SEM medicao (a base e o tamanho das imagens de contêiner arm64 da rodada 1 mais kernel e Plasma).
# Substituidas pelos tamanhos reais quando existir manifesto do CI.
ESTIMATIVA = {
    "live": 3 * GIB,
    "debian-lite": int(0.9e9), "fedora-bootc-lite": int(1.8e9), "alma-atomic-lite": int(1.5e9),
    "debian-comum": int(1.4e9), "fedora-bootc-comum": int(2.4e9), "alma-atomic-comum": int(2.0e9),
}

SHA = re.compile(r"^[0-9a-f]{64}$")
NOME = re.compile(r"^[A-Za-z0-9._-]{1,120}$")
COMMIT = re.compile(r"^[0-9a-f]{7,40}$")


def sha256_arquivo(caminho):
    h = hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(8 * MIB), b""):
            h.update(bloco)
    return h.hexdigest()


def alinhar(n, a=MIB):
    return (n + a - 1) // a * a


def cmd_meta(args):
    o = {}
    chaves = {"--id": "id", "--base": "base", "--edicao": "edicao", "--arquivo": "arquivo", "--tamanho-virtual": "tamanho_virtual",
              "--arquitetura": "arquitetura", "--bootc": "bootc", "--partes-dir": "partes_dir", "--tamanho-particao": "tamanho_particao",
              "--sha256-particao": "sha256_particao"}
    while args:
        if args[0] == "--live":
            o["live"] = True; args = args[1:]; continue
        if args[0] not in chaves:
            raise SystemExit("opcao desconhecida: " + args[0])
        o[chaves[args[0]]] = args[1]; args = args[2:]
    arq = o["arquivo"]
    saida = {"arquivo": os.path.basename(arq), "tamanho": os.path.getsize(arq), "sha256": sha256_arquivo(arq), "partes": []}
    pdir = o.get("partes_dir")
    if pdir:
        base = os.path.basename(arq)
        for nome in sorted(os.listdir(pdir)):
            if re.fullmatch(re.escape(base) + r"\.parte-[0-9]{3}", nome):
                p = os.path.join(pdir, nome)
                saida["partes"].append({"arquivo": nome, "tamanho": os.path.getsize(p), "sha256": sha256_arquivo(p)})
        if saida["partes"] and sum(p["tamanho"] for p in saida["partes"]) != saida["tamanho"]:
            raise SystemExit("a soma das partes difere do tamanho do arquivo")
    if o.get("live"):
        saida["tamanho_particao"] = int(o["tamanho_particao"])
        saida["sha256_particao"] = o["sha256_particao"]
        saida["_tipo"] = "live"
    else:
        saida.update({"id": o["id"], "base": o["base"], "edicao": o["edicao"], "formato": "qcow2-zstd",
                      "tamanho_virtual": int(o["tamanho_virtual"]), "arquitetura": o.get("arquitetura", "x86-64"),
                      "bootc": o.get("bootc", "false") == "true", "_tipo": "imagem"})
    json.dump(saida, sys.stdout, ensure_ascii=False, indent=2, sort_keys=True)
    print()
    return 0


def cmd_gerar(args):
    v = {}
    metas = []
    while args:
        if args[0] in ("--versao", "--commit", "--bancada-commit", "--data-utc"):
            v[args[0][2:]] = args[1]; args = args[2:]
        else:
            metas.append(args[0]); args = args[1:]
    import datetime
    live, imagens = None, []
    for m in metas:
        with open(m, encoding="utf-8") as f:
            j = json.load(f)
        tipo = j.pop("_tipo")
        if tipo == "live":
            live = j
        else:
            imagens.append(j)
    imagens.sort(key=lambda i: ORDEM.index(i["id"]) if i["id"] in ORDEM else 99)
    man = {
        "esquema": "beta.pendrive/v1", "versao": v["versao"],
        "data_utc": v.get("data-utc") or datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "commit": v["commit"], "bancada_x86": {"commit": v["bancada-commit"]}, "live": live, "imagens": imagens,
    }
    corpo = json.dumps(man, ensure_ascii=False, sort_keys=True)
    man["etiqueta"] = "%s %s" % (v["versao"], hashlib.sha256(corpo.encode()).hexdigest()[:8])
    json.dump(man, sys.stdout, ensure_ascii=False, indent=2, sort_keys=True)
    print()
    return 0


def erros_arquivo_base(a, onde, limite_parte=2 * GIB):
    e = []
    if not isinstance(a, dict):
        return [onde + ": nao e objeto"]
    if not NOME.match(str(a.get("arquivo", ""))):
        e.append(onde + ": nome de arquivo invalido (so letras, numeros, ponto, hifen, sublinhado)")
    if not isinstance(a.get("tamanho"), int) or a["tamanho"] < 1:
        e.append(onde + ": tamanho invalido")
    if not SHA.match(str(a.get("sha256", ""))):
        e.append(onde + ": sha256 invalido")
    if not isinstance(a.get("partes"), list):
        e.append(onde + ": 'partes' ausente")
    else:
        for i, p in enumerate(a["partes"]):
            if not NOME.match(str(p.get("arquivo", ""))) or not SHA.match(str(p.get("sha256", ""))):
                e.append("%s: parte %d invalida" % (onde, i))
            elif not isinstance(p.get("tamanho"), int) or not (0 < p["tamanho"] < limite_parte):
                e.append("%s: parte %d com tamanho fora de 1..2 GiB" % (onde, i))
        if a["partes"] and isinstance(a.get("tamanho"), int) and sum(p.get("tamanho", 0) for p in a["partes"]) != a["tamanho"]:
            e.append(onde + ": a soma das partes difere do tamanho")
    return e


def erros_manifesto(m):
    e = []
    if m.get("esquema") != "beta.pendrive/v1":
        e.append("esquema deve ser beta.pendrive/v1")
    for k in ("versao", "data_utc", "commit", "bancada_x86", "live", "imagens"):
        if k not in m:
            e.append("falta o campo " + k)
    if e:
        return e
    if not re.fullmatch(r"[A-Za-z0-9._-]{1,64}", str(m["versao"])):
        e.append("versao invalida")
    if not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z", str(m["data_utc"])):
        e.append("data_utc invalida")
    if not COMMIT.match(str(m["commit"])) or not COMMIT.match(str(m["bancada_x86"].get("commit", ""))):
        e.append("commit invalido")
    e += erros_arquivo_base(m["live"], "live")
    if not isinstance(m["live"].get("tamanho_particao"), int) or not SHA.match(str(m["live"].get("sha256_particao", ""))):
        e.append("live: tamanho_particao ou sha256_particao invalido")
    if not isinstance(m["imagens"], list) or not m["imagens"]:
        e.append("imagens vazio")
        return e
    ids = set()
    for i in m["imagens"]:
        onde = "imagem " + str(i.get("id"))
        e += erros_arquivo_base(i, onde)
        if not re.fullmatch(r"[a-z0-9-]{3,40}", str(i.get("id", ""))) or i.get("id") in ids:
            e.append(onde + ": id invalido ou repetido")
        ids.add(i.get("id"))
        if i.get("base") not in ("debian", "fedora-bootc", "alma-atomic"):
            e.append(onde + ": base desconhecida")
        if i.get("edicao") not in ("lite", "comum"):
            e.append(onde + ": edicao desconhecida")
        if i.get("formato") != "qcow2-zstd":
            e.append(onde + ": formato deve ser qcow2-zstd")
        if i.get("arquitetura") not in ("x86-64", "x86-64-v2"):
            e.append(onde + ": arquitetura invalida")
        if not isinstance(i.get("tamanho_virtual"), int) or i["tamanho_virtual"] < 1:
            e.append(onde + ": tamanho_virtual invalido")
    return e


def nomes_do_ativo(a):
    return [p["arquivo"] for p in a["partes"]] if a["partes"] else [a["arquivo"]]


def cmd_validar(args):
    caminho = args[0]
    pasta = args[2] if len(args) >= 3 and args[1] == "--pasta" else None
    with open(caminho, encoding="utf-8") as f:
        m = json.load(f)
    e = erros_manifesto(m)
    if pasta and not e:
        for a in [m["live"]] + m["imagens"]:
            ativos = a["partes"] if a["partes"] else [a]
            for p in ativos:
                c = os.path.join(pasta, p["arquivo"])
                if not os.path.isfile(c):
                    e.append("ausente na pasta: " + p["arquivo"])
                elif os.path.getsize(c) != p["tamanho"]:
                    e.append("tamanho diferente: " + p["arquivo"])
                elif sha256_arquivo(c) != p["sha256"]:
                    e.append("sha256 diferente: " + p["arquivo"])
    for x in e:
        print("ERRO:", x, file=sys.stderr)
    if not e:
        print("manifesto ok: versao %s, %d imagens" % (m["versao"], len(m["imagens"])))
    return 1 if e else 0


def cmd_lista(args):
    with open(args[0], encoding="utf-8") as f:
        m = json.load(f)
    L = m["live"]
    print("\t".join(["live", "live", "-", L["arquivo"], str(L["tamanho"]), L["sha256"], str(L["tamanho_particao"]), ",".join(p["arquivo"] for p in L["partes"]) or "-"]))
    for i in m["imagens"]:
        print("\t".join([i["id"], i["base"], i["edicao"], i["arquivo"], str(i["tamanho"]), i["sha256"], str(i["tamanho_virtual"]), ",".join(p["arquivo"] for p in i["partes"]) or "-"]))
    return 0


def tamanhos_para(m):
    if m is None:
        return ESTIMATIVA["live"], {k: v for k, v in ESTIMATIVA.items() if k != "live"}
    return m["live"]["tamanho_particao"], {i["id"]: i["tamanho"] for i in m["imagens"]}


def escolher(live, imagens, capacidade, perfil="auto"):
    ordem = [i for i in ORDEM if i in imagens] + [i for i in imagens if i not in ORDEM]
    if perfil == "lite":
        ordem = [i for i in ordem if i.endswith("-lite")]
    usado = alinhar(live) + RESERVA_RESULTADOS
    escolhidas = []
    for i in ordem:
        custo = alinhar(imagens[i])
        if usado + custo + FOLGA_IMAGENS <= capacidade:
            usado += custo
            escolhidas.append(i)
    return escolhidas


def cmd_selecionar(args):
    with open(args[0], encoding="utf-8") as f:
        m = json.load(f)
    cap, perfil = None, "auto"
    a = args[1:]
    while a:
        if a[0] == "--capacidade-bytes":
            cap = int(a[1])
        elif a[0] == "--perfil":
            perfil = a[1]
        else:
            raise SystemExit("opcao desconhecida: " + a[0])
        a = a[2:]
    live, imagens = tamanhos_para(m)
    print(",".join(escolher(live, imagens, cap, perfil)))
    return 0


def cmd_layout(args):
    with open(args[0], encoding="utf-8") as f:
        m = json.load(f)
    cap, ids = None, []
    a = args[1:]
    while a:
        if a[0] == "--capacidade-bytes":
            cap = int(a[1])
        elif a[0] == "--ids":
            ids = [x for x in a[1].split(",") if x]
        else:
            raise SystemExit("opcao desconhecida: " + a[0])
        a = a[2:]
    live, imagens = tamanhos_para(m)
    falta = [i for i in ids if i not in imagens]
    if falta:
        raise SystemExit("imagem fora do manifesto: " + ",".join(falta))
    p1 = alinhar(m["live"]["tamanho_particao"])
    p2 = alinhar(sum(alinhar(imagens[i]) for i in ids) + FOLGA_IMAGENS)
    # 1 MiB no inicio (alinhamento) e 1 MiB no fim (GPT de reserva).
    p3 = cap - p1 - p2 - 2 * MIB
    print(json.dumps({"live": p1, "imagens": p2, "resultados": p3, "ok": p3 >= RESERVA_RESULTADOS}))
    return 0 if p3 >= RESERVA_RESULTADOS else 4


def cmd_minimo(args):
    """Menor pendrive que serve: live + reserva + as imagens de --ids (padrao: a menor imagem)."""
    with open(args[0], encoding="utf-8") as f:
        m = json.load(f)
    live, imagens = tamanhos_para(m)
    ids = [x for x in args[2].split(",") if x] if len(args) >= 3 and args[1] == "--ids" else [min(imagens, key=imagens.get)]
    falta = [i for i in ids if i not in imagens]
    if falta:
        raise SystemExit("imagem fora do manifesto: " + ",".join(falta))
    print(alinhar(live) + RESERVA_RESULTADOS + alinhar(sum(alinhar(imagens[i]) for i in ids) + FOLGA_IMAGENS) + 2 * MIB)
    return 0


def cmd_capacidade(args):
    m = None
    if args:
        with open(args[0], encoding="utf-8") as f:
            m = json.load(f)
    live, imagens = tamanhos_para(m)
    fonte = "medido no CI" if m else "ESTIMATIVA, sem medicao"
    gb = lambda n: "%.1f" % (n / 1e9)
    print("Fonte dos tamanhos: %s. Live: %s GB. Reserva de resultados: %s GB." % (fonte, gb(live), gb(RESERVA_RESULTADOS)))
    print("| Imagem | Tamanho comprimido (GB) |\n|---|---|")
    for i in ORDEM:
        if i in imagens:
            print("| %s | %s |" % (i, gb(imagens[i])))
    print("\n| Perfil | Uso planejado (GB) | Imagens que cabem | Total de imagens (GB) | Resultados (GB) |\n|---|---|---|---|---|")
    for nome, cap in PERFIS_NOMINAIS.items():
        esc = escolher(live, imagens, cap)
        tot = sum(alinhar(imagens[i]) for i in esc)
        p2 = alinhar(tot + FOLGA_IMAGENS)
        print("| %s | %s | %d: %s | %s | %s |" % (nome, gb(cap), len(esc), ", ".join(esc), gb(tot), gb(cap - alinhar(live) - p2 - 2 * MIB)))
    return 0


def main(argv):
    cmds = {"meta": cmd_meta, "gerar": cmd_gerar, "validar": cmd_validar, "lista": cmd_lista, "selecionar": cmd_selecionar,
            "layout": cmd_layout, "minimo": cmd_minimo, "capacidade": cmd_capacidade}
    if len(argv) < 2 or argv[1] not in cmds:
        print(__doc__, file=sys.stderr)
        return 2
    return cmds[argv[1]](argv[2:])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
