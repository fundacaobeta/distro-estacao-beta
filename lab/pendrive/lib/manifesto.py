#!/usr/bin/env python3
"""Manifesto beta.pendrive/v2: gerar, validar, listar, dimensionar e produzir o menu GRUB (so biblioteca padrao do Python 3).

Cada candidata (base x edicao) e um conjunto de tres arquivos que dao boot direto do pendrive: kernel, initramfs e a raiz
(squashfs). Nao ha sistema live separado nem imagem de disco. O pendrive tem duas particoes: BETA-BOOT (FAT32, ESP, com o
GRUB e as candidatas) e BETA-RES (FAT32, resultados).

  manifesto.py meta --esp --arquivo F --tamanho-extraido N --origem TEXTO [--partes-dir D]   -> JSON do ESP
  manifesto.py meta --candidata --id ID --base B --edicao E --kernel F --initrd F --raiz F [--partes-dir D] [--arquitetura A]
  manifesto.py gerar --versao V --commit C --bancada-commit C [--data-utc T] ESP.meta.json CAND.meta...  > manifesto.json
  manifesto.py validar MANIFESTO.json [--pasta DIR]          # esquema (e arquivos/hashes, se --pasta)
  manifesto.py lista MANIFESTO.json                          # TSV: id base edicao tamanho_total secure_boot arquivos
  manifesto.py arquivos MANIFESTO.json ID                    # TSV: papel nome tamanho sha256 partes (esp = ID "esp")
  manifesto.py partes MANIFESTO.json                         # TSV: arquivo sha256 de cada parte (.parte-NNN) de todos os ativos
  manifesto.py selecionar MANIFESTO.json --capacidade-bytes N [--perfil auto|lite|todas]
  manifesto.py minimo MANIFESTO.json [--ids a,b]              # bytes minimos do pendrive
  manifesto.py layout MANIFESTO.json --capacidade-bytes N --ids a,b,c   # JSON com os tamanhos das 2 particoes
  manifesto.py grub MANIFESTO.json --ids a,b,c [--escolar a,b] [--padrao ID] [--extra "args"] [--tempo S]   # grub.cfg em stdout
      --escolar: entrada a mais "Escolar (aluno)" sobre cada candidata Lite listada, com os MESMOS arquivos
      (kernel, initrd e raiz) e ESCOLAR_ARGS no fim. A Escolar nao tem imagem propria (D33): id da entrada <id>-escolar.
  manifesto.py capacidade [MANIFESTO.json]                   # tabela 32 e 64 GB (usa estimativas se nao houver manifesto)
"""
import hashlib
import json
import os
import re
import sys

MIB = 1024 * 1024
GIB = 1024 * MIB
# Minimo da particao de resultados (a variavel e so para teste). Os resultados em JSONL pesam KB; o resto do pendrive sobra para BETA-RES.
RESERVA_RESULTADOS = int(os.environ.get("BETA_PENDRIVE_RESERVA_MIB", 1024)) * MIB
FOLGA_BOOT = int(os.environ.get("BETA_PENDRIVE_FOLGA_MIB", 256)) * MIB           # folga do FAT32 de BETA-BOOT (tabelas, clusters, GRUB)
MIN_BOOT = int(os.environ.get("BETA_PENDRIVE_BOOT_MIN_MIB", 256)) * MIB          # FAT32 pede um minimo de clusters
PERFIS_NOMINAIS = {"32 GB": 30 * 10**9, "64 GB": 60 * 10**9}   # uso planejado, abaixo do nominal (pendrives rendem menos)
ORDEM = ["debian-lite", "fedora-bootc-lite", "alma-atomic-lite", "debian-comum", "fedora-bootc-comum", "alma-atomic-comum"]
BASES = {"debian": "Debian 13", "fedora-bootc": "Fedora bootc 43", "alma-atomic": "AlmaLinux 10 Atomic (x86-64-v2)"}
LIMITE_FAT32 = 4 * GIB - 1   # maior arquivo que o FAT32 aceita
PAPEIS = ("kernel", "initrd", "raiz")
NOME_NO_PENDRIVE = {"kernel": "vmlinuz", "initrd": "initrd.img", "raiz": "raiz.squashfs"}
NOME_NO_PENDRIVE_DEBIAN_RAIZ = "filesystem.squashfs"   # o live-boot procura *.squashfs no diretorio; mantemos o nome canonico

# Estimativas SEM medicao (tamanho comprimido de kernel + initramfs + squashfs xz, com firmware nao livre do laboratorio).
# Substituidas pelos tamanhos reais quando existir manifesto do CI.
ESTIMATIVA_ESP = 8 * MIB
ESTIMATIVA = {
    "debian-lite": int(1.3e9), "fedora-bootc-lite": int(2.1e9), "alma-atomic-lite": int(1.8e9),
    "debian-comum": int(1.9e9), "fedora-bootc-comum": int(2.8e9), "alma-atomic-comum": int(2.4e9),
}

SHA = re.compile(r"^[0-9a-f]{64}$")
NOME = re.compile(r"^[A-Za-z0-9._-]{1,120}$")
COMMIT = re.compile(r"^[0-9a-f]{7,64}$")  # SHA-1 (40) ou SHA-256 (64): o repositório usa SHA-256
ID_RE = re.compile(r"^[a-z0-9-]{3,40}$")

# Argumentos de kernel. Nada aqui monta, ativa nem grava em disco interno:
#  - systemd.gpt_auto=0 e rd.systemd.gpt_auto=0: sem montagem automatica de particoes por tipo GPT (ESP, /home, swap);
#  - fstab=no: o systemd ignora o /etc/fstab;  noresume: nao tenta retomar de hibernacao em swap de disco;
#  - systemd.mask=swap.target: nenhuma troca em disco;
#  - rd.lvm=0 rd.md=0 rd.luks=0 rd.multipath=0 rd.dm=0 (Fedora e Alma): o initramfs nao monta LVM, RAID, LUKS nem multipath.
ARGS_COMUNS = ("console=tty0 console=ttyS0,115200 systemd.gpt_auto=0 rd.systemd.gpt_auto=0 fstab=no noresume "
               "systemd.mask=swap.target systemd.unit=multi-user.target")
ARGS_RPM = ("rd.lvm=0 rd.md=0 rd.luks=0 rd.multipath=0 rd.dm=0 selinux=0 enforcing=0 rd.live.image rd.live.overlay.overlayfs=1 "
            "rd.live.squashimg=%(raiz)s root=live:LABEL=BETA-BOOT rd.live.dir=beta/%(id)s")
ARGS_DEBIAN = ("boot=live components nopersistence noeject live-media=/dev/disk/by-label/BETA-BOOT "
               "live-media-path=/beta/%(id)s locales=pt_BR.UTF-8 keyboard-layouts=br")


def sha256_arquivo(caminho):
    h = hashlib.sha256()
    with open(caminho, "rb") as f:
        for bloco in iter(lambda: f.read(8 * MIB), b""):
            h.update(bloco)
    return h.hexdigest()


def alinhar(n, a=MIB):
    return (n + a - 1) // a * a


def nome_raiz(base):
    return NOME_NO_PENDRIVE_DEBIAN_RAIZ if base == "debian" else NOME_NO_PENDRIVE["raiz"]


def args_boot(base, id_):
    """Linha de comando do kernel da candidata (ARGS_COMUNS + a especifica da familia)."""
    espec = ARGS_DEBIAN if base == "debian" else ARGS_RPM
    return ARGS_COMUNS + " " + espec % {"id": id_, "raiz": nome_raiz(base)}


def _arquivo_meta(caminho, partes_dir):
    saida = {"arquivo": os.path.basename(caminho), "tamanho": os.path.getsize(caminho), "sha256": sha256_arquivo(caminho), "partes": []}
    if partes_dir:
        base = os.path.basename(caminho)
        for nome in sorted(os.listdir(partes_dir)):
            if re.fullmatch(re.escape(base) + r"\.parte-[0-9]{3}", nome):
                p = os.path.join(partes_dir, nome)
                saida["partes"].append({"arquivo": nome, "tamanho": os.path.getsize(p), "sha256": sha256_arquivo(p)})
        if saida["partes"] and sum(p["tamanho"] for p in saida["partes"]) != saida["tamanho"]:
            raise SystemExit("a soma das partes difere do tamanho do arquivo " + caminho)
    return saida


def cmd_meta(args):
    o = {}
    chaves = {"--id": "id", "--base": "base", "--edicao": "edicao", "--arquivo": "arquivo", "--arquitetura": "arquitetura",
              "--partes-dir": "partes_dir", "--tamanho-extraido": "tamanho_extraido", "--origem": "origem",
              "--kernel": "kernel", "--initrd": "initrd", "--raiz": "raiz", "--bootc": "bootc"}
    while args:
        if args[0] in ("--esp", "--candidata"):
            o["tipo"] = args[0][2:]; args = args[1:]; continue
        if args[0] not in chaves:
            raise SystemExit("opcao desconhecida: " + args[0])
        o[chaves[args[0]]] = args[1]; args = args[2:]
    pdir = o.get("partes_dir")
    if o.get("tipo") == "esp":
        saida = _arquivo_meta(o["arquivo"], pdir)
        saida.update({"tamanho_extraido": int(o["tamanho_extraido"]), "origem": o.get("origem", ""), "_tipo": "esp"})
    elif o.get("tipo") == "candidata":
        base = o["base"]
        arqs = {p: _arquivo_meta(o[p], pdir) for p in PAPEIS}
        saida = {"id": o["id"], "base": base, "edicao": o["edicao"], "arquitetura": o.get("arquitetura", "x86-64"),
                 "bootc": o.get("bootc", "false") == "true", "secure_boot": base == "debian", "firmware_nao_livre": True,
                 "arquivos": arqs, "boot": {"kernel": "vmlinuz", "initrd": "initrd.img", "raiz": nome_raiz(base), "args": args_boot(base, o["id"])},
                 "_tipo": "candidata"}
    else:
        raise SystemExit("use --esp ou --candidata")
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
    esp, cands = None, []
    for m in metas:
        with open(m, encoding="utf-8") as f:
            j = json.load(f)
        tipo = j.pop("_tipo")
        if tipo == "esp":
            esp = j
        else:
            cands.append(j)
    cands.sort(key=lambda i: ORDEM.index(i["id"]) if i["id"] in ORDEM else 99)
    man = {
        "esquema": "beta.pendrive/v2", "versao": v["versao"],
        "data_utc": v.get("data-utc") or datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "commit": v["commit"], "bancada_x86": {"commit": v["bancada-commit"]}, "esp": esp, "candidatas": cands,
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
    elif a["tamanho"] > LIMITE_FAT32:
        e.append(onde + ": maior que o limite de 4 GiB do FAT32")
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
    if m.get("esquema") != "beta.pendrive/v2":
        e.append("esquema deve ser beta.pendrive/v2 (o v1, com live e imagens qcow2, foi substituido)")
        return e
    for k in ("versao", "data_utc", "commit", "bancada_x86", "esp", "candidatas"):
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
    e += erros_arquivo_base(m["esp"], "esp")
    if not isinstance(m["esp"].get("tamanho_extraido"), int) or m["esp"]["tamanho_extraido"] < 1:
        e.append("esp: tamanho_extraido invalido")
    if not isinstance(m["candidatas"], list) or not m["candidatas"]:
        e.append("candidatas vazio")
        return e
    ids = set()
    for i in m["candidatas"]:
        onde = "candidata " + str(i.get("id"))
        if not ID_RE.match(str(i.get("id", ""))) or i.get("id") in ids:
            e.append(onde + ": id invalido ou repetido")
        ids.add(i.get("id"))
        if i.get("base") not in BASES:
            e.append(onde + ": base desconhecida")
        if i.get("edicao") not in ("lite", "comum"):
            e.append(onde + ": edicao desconhecida")
        if i.get("id") != "%s-%s" % (i.get("base"), i.get("edicao")):
            e.append(onde + ": id deve ser <base>-<edicao>")
        if i.get("arquitetura") not in ("x86-64", "x86-64-v2"):
            e.append(onde + ": arquitetura invalida")
        for k in ("bootc", "secure_boot", "firmware_nao_livre"):
            if not isinstance(i.get(k), bool):
                e.append("%s: %s deve ser booleano" % (onde, k))
        arqs = i.get("arquivos")
        if not isinstance(arqs, dict) or set(arqs) != set(PAPEIS):
            e.append(onde + ": arquivos deve ter kernel, initrd e raiz")
        else:
            for p in PAPEIS:
                e += erros_arquivo_base(arqs[p], "%s/%s" % (onde, p))
        b = i.get("boot")
        if not isinstance(b, dict):
            e.append(onde + ": falta boot")
            continue
        for k in ("kernel", "initrd", "raiz"):
            if not NOME.match(str(b.get(k, ""))):
                e.append("%s: boot.%s invalido" % (onde, k))
        args = str(b.get("args", ""))
        if not args or any(c in args for c in "\n\r\"'\\`$;{}"):
            e.append(onde + ": boot.args vazio ou com caractere proibido no GRUB")
        for exigido in ("systemd.gpt_auto=0", "fstab=no", "noresume", "systemd.mask=swap.target"):
            if exigido not in args.split():
                e.append("%s: boot.args sem %s (isolamento dos discos internos)" % (onde, exigido))
        if i.get("base") == "debian":
            if "boot=live" not in args.split() or "live-media-path=/beta/%s" % i.get("id") not in args.split():
                e.append(onde + ": boot.args do Debian sem boot=live e live-media-path")
        elif "root=live:LABEL=BETA-BOOT" not in args.split() or "rd.live.dir=beta/%s" % i.get("id") not in args.split():
            e.append(onde + ": boot.args sem root=live:LABEL=BETA-BOOT e rd.live.dir")
    return e


def todos_os_ativos(m):
    """(nome_logico, arquivo_base) de tudo que o manifesto lista."""
    out = [("esp", m["esp"])]
    for i in m["candidatas"]:
        for p in PAPEIS:
            out.append(("%s/%s" % (i["id"], p), i["arquivos"][p]))
    return out


def cmd_validar(args):
    caminho = args[0]
    pasta = args[2] if len(args) >= 3 and args[1] == "--pasta" else None
    with open(caminho, encoding="utf-8") as f:
        m = json.load(f)
    e = erros_manifesto(m)
    if pasta and not e:
        for nome, a in todos_os_ativos(m):
            for p in (a["partes"] if a["partes"] else [a]):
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
        print("manifesto ok: versao %s, %d candidatas" % (m["versao"], len(m["candidatas"])))
    return 1 if e else 0


def carregar(caminho):
    with open(caminho, encoding="utf-8") as f:
        return json.load(f)


def tamanho_candidata(c):
    return sum(alinhar(c["arquivos"][p]["tamanho"]) for p in PAPEIS)


def cmd_lista(args):
    m = carregar(args[0])
    for i in m["candidatas"]:
        print("\t".join([i["id"], i["base"], i["edicao"], str(sum(i["arquivos"][p]["tamanho"] for p in PAPEIS)),
                         "sim" if i["secure_boot"] else "nao", ",".join(i["arquivos"][p]["arquivo"] for p in PAPEIS)]))
    return 0


def cmd_arquivos(args):
    m = carregar(args[0])
    alvo = args[1]
    if alvo == "esp":
        itens = [("esp", m["esp"])]
    else:
        c = [i for i in m["candidatas"] if i["id"] == alvo]
        if not c:
            raise SystemExit("candidata fora do manifesto: " + alvo)
        itens = [(p, c[0]["arquivos"][p]) for p in PAPEIS]
    for papel, a in itens:
        print("\t".join([papel, a["arquivo"], str(a["tamanho"]), a["sha256"], ",".join(p["arquivo"] for p in a["partes"]) or "-"]))
    return 0


def cmd_partes(args):
    m = carregar(args[0])
    for nome, a in todos_os_ativos(m):
        for p in a["partes"]:
            print("%s\t%s" % (p["arquivo"], p["sha256"]))
    return 0


def tamanhos_para(m):
    """(tamanho do ESP extraido, {id: bytes alinhados dos 3 arquivos})."""
    if m is None:
        return ESTIMATIVA_ESP, {k: alinhar(v) for k, v in ESTIMATIVA.items()}
    return m["esp"]["tamanho_extraido"], {i["id"]: tamanho_candidata(i) for i in m["candidatas"]}


def tam_boot(esp, ids_tam):
    return max(MIN_BOOT, alinhar(alinhar(esp) + sum(ids_tam) + FOLGA_BOOT))


def escolher(esp, cands, capacidade, perfil="auto"):
    ordem = [i for i in ORDEM if i in cands] + [i for i in cands if i not in ORDEM]
    if perfil == "lite":
        ordem = [i for i in ordem if i.endswith("-lite")]
    escolhidas, soma = [], 0
    for i in ordem:
        if tam_boot(esp, [soma + cands[i]]) + RESERVA_RESULTADOS + 2 * MIB <= capacidade:
            soma += cands[i]
            escolhidas.append(i)
    return escolhidas


def _args(a, validas):
    r, a = {}, list(a)
    while a:
        if a[0] not in validas:
            raise SystemExit("opcao desconhecida: " + a[0])
        r[a[0]] = a[1]; a = a[2:]
    return r


def cmd_selecionar(args):
    m = carregar(args[0])
    o = _args(args[1:], ("--capacidade-bytes", "--perfil"))
    esp, cands = tamanhos_para(m)
    print(",".join(escolher(esp, cands, int(o["--capacidade-bytes"]), o.get("--perfil", "auto"))))
    return 0


def cmd_layout(args):
    m = carregar(args[0])
    o = _args(args[1:], ("--capacidade-bytes", "--ids"))
    cap, ids = int(o["--capacidade-bytes"]), [x for x in o["--ids"].split(",") if x]
    esp, cands = tamanhos_para(m)
    falta = [i for i in ids if i not in cands]
    if falta:
        raise SystemExit("candidata fora do manifesto: " + ",".join(falta))
    p1 = tam_boot(esp, [cands[i] for i in ids])
    p2 = cap - p1 - 2 * MIB     # 1 MiB no inicio (alinhamento) e 1 MiB no fim (GPT de reserva)
    print(json.dumps({"boot": p1, "resultados": p2, "ok": p2 >= RESERVA_RESULTADOS}))
    return 0 if p2 >= RESERVA_RESULTADOS else 4


def cmd_minimo(args):
    """Menor pendrive que serve: ESP + reserva de resultados + as candidatas de --ids (padrao: a menor)."""
    m = carregar(args[0])
    esp, cands = tamanhos_para(m)
    ids = [x for x in args[2].split(",") if x] if len(args) >= 3 and args[1] == "--ids" else [min(cands, key=cands.get)]
    falta = [i for i in ids if i not in cands]
    if falta:
        raise SystemExit("candidata fora do manifesto: " + ",".join(falta))
    print(tam_boot(esp, [cands[i] for i in ids]) + RESERVA_RESULTADOS + 2 * MIB)
    return 0


# Edicao Escolar no pendrive (D33: rotulo de politica mais perfil, sem imagem propria; D24: filtro restrito so para aluno).
# A entrada reaproveita os arquivos da candidata Lite e so acrescenta estes argumentos, que o beta-edicao le no boot.
ESCOLAR_ARGS = "beta.edicao=escolar beta.perfil=escola"
SUFIXO_ESCOLAR = "-escolar"


def rotulo(c, escolar=False):
    ed = "Lite" if c["edicao"] == "lite" else "Comum"
    if escolar:
        ed += ", edicao Escolar (aluno)"
    sb = "Secure Boot ok" if c["secure_boot"] else "desligue o Secure Boot"
    return "%s, %s [%s]" % (BASES[c["base"]], ed, sb)


def entradas_escolar(m, ids, escolar):
    """Ids das candidatas que ganham a entrada Escolar. So Lite e so entre as gravadas (mesmos arquivos)."""
    por_id = {c["id"]: c for c in m["candidatas"]}
    for i in escolar:
        if i not in ids:
            raise SystemExit("--escolar fora de --ids (a Escolar usa os arquivos de uma candidata gravada): " + i)
        if por_id[i]["edicao"] != "lite":
            raise SystemExit("--escolar so sobre candidata Lite: " + i)
    return [i for i in ids if i in escolar]


def grub_cfg(m, ids, padrao=None, extra="", tempo=30, escolar=()):
    """grub.cfg do pendrive (so comandos embutidos no GRUB assinado do Debian: search, linux, initrd, menuentry, echo)."""
    por_id = {c["id"]: c for c in m["candidatas"]}
    falta = [i for i in ids if i not in por_id]
    if falta:
        raise SystemExit("candidata fora do manifesto: " + ",".join(falta))
    esc = entradas_escolar(m, ids, escolar)
    if padrao is not None and padrao not in ids + [i + SUFIXO_ESCOLAR for i in esc]:
        raise SystemExit("--padrao fora de --ids: " + padrao)
    if extra and any(c in extra for c in "\n\r\"'\\`$;{}"):
        raise SystemExit("--extra com caractere proibido")
    L = ["# Gerado por lab/pendrive/lib/manifesto.py grub (manifesto %s). Nao edite." % m["versao"],
         "# Estacao Beta: menu unico do pendrive universal. Cada entrada da boot direto numa candidata; a raiz fica na RAM",
         "# (overlay sobre um squashfs deste pendrive). Nenhuma entrada monta ou grava em disco interno.",
         "set timeout=%d" % (0 if extra and padrao else tempo),
         "set timeout_style=menu",
         "set default=%s" % (padrao if padrao else ids[0]),
         "search --no-floppy --label --set=beta BETA-BOOT",
         "echo 'Estacao Beta, pendrive da bancada x86. Versao %s.'" % m["versao"],
         ""]
    # As entradas Escolar vem depois de todas as candidatas: a ordem e a entrada padrao das demais nao mudam.
    for i, e in [(i, False) for i in ids] + [(i, True) for i in esc]:
        c = por_id[i]
        b = c["boot"]
        args = b["args"] + ((" " + ESCOLAR_ARGS) if e else "") + ((" " + extra) if extra else "")
        eid = i + (SUFIXO_ESCOLAR if e else "")
        L += ["menuentry '%s' --id %s {" % (rotulo(c, e), eid),
              "  echo 'Carregando %s (a raiz sobe para a RAM; espere)...'" % eid,
              "  linux ($beta)/beta/%s/%s %s" % (i, b["kernel"], args),
              "  initrd ($beta)/beta/%s/%s" % (i, b["initrd"]),
              "}"]
    return "\n".join(L) + "\n"


def cmd_grub(args):
    m = carregar(args[0])
    o = _args(args[1:], ("--ids", "--padrao", "--extra", "--tempo", "--escolar"))
    ids = [x for x in o["--ids"].split(",") if x]
    esc = [x for x in o.get("--escolar", "").split(",") if x]
    sys.stdout.write(grub_cfg(m, ids, o.get("--padrao"), o.get("--extra", ""), int(o.get("--tempo", 30)), esc))
    return 0


def cmd_capacidade(args):
    m = carregar(args[0]) if args else None
    esp, cands = tamanhos_para(m)
    fonte = "medido no CI" if m else "ESTIMATIVA, sem medicao"
    gb = lambda n: "%.1f" % (n / 1e9)
    print("Fonte dos tamanhos: %s. ESP (GRUB e shim): %.0f MB. Reserva minima de BETA-RES: %s GB." % (fonte, esp / 1e6, gb(RESERVA_RESULTADOS)))
    print("| Candidata | Kernel + initramfs + raiz, comprimidos (GB) |\n|---|---|")
    for i in ORDEM:
        if i in cands:
            print("| %s | %s |" % (i, gb(cands[i])))
    print("\n| Perfil | Uso planejado (GB) | Candidatas que cabem | BETA-BOOT (GB) | BETA-RES (GB) |\n|---|---|---|---|---|")
    for nome, cap in PERFIS_NOMINAIS.items():
        esc = escolher(esp, cands, cap)
        p1 = tam_boot(esp, [cands[i] for i in esc])
        print("| %s | %s | %d: %s | %s | %s |" % (nome, gb(cap), len(esc), ", ".join(esc), gb(p1), gb(cap - p1 - 2 * MIB)))
    return 0


def main(argv):
    cmds = {"meta": cmd_meta, "gerar": cmd_gerar, "validar": cmd_validar, "lista": cmd_lista, "arquivos": cmd_arquivos, "partes": cmd_partes,
            "selecionar": cmd_selecionar, "layout": cmd_layout, "minimo": cmd_minimo, "grub": cmd_grub, "capacidade": cmd_capacidade}
    if len(argv) < 2 or argv[1] not in cmds:
        print(__doc__, file=sys.stderr)
        return 2
    return cmds[argv[1]](argv[2:])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
