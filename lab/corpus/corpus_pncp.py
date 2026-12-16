#!/usr/bin/env python3
"""Baixa anexos de escritório (docx/xlsx/pptx/odt/ods/doc/xls) de editais públicos do PNCP.

Uso:   corpus_pncp.py <busca.jsonl> [saida]
         busca.jsonl  lista de compras gerada por pesquisa/compras/coleta.py busca
         saida        diretório do corpus (padrão: ./dados/pncp, ou a variável CORPUS_PNCP)
Env:   CORPUS_PNCP  diretório de saída; SEMENTE (padrão 7) para o sorteio das compras
Saída: <saida>/<ext>/NNNN.<ext> e <saida>/meta.jsonl com arquivo (relativo a <saida>), nome_original,
       origem (URL), bytes e sha256. Os arquivos NÃO são versionados; o que entra no git é o manifesto
       (lab/corpus/manifesto-pncp.csv), que o baixar.py usa para reconstruir o corpus.
Os anexos são atos oficiais de licitação (Lei 9.610/1998, art. 8o)."""
import hashlib, json, os, random, re, sys, time, urllib.parse, urllib.request, zipfile, io, concurrent.futures as cf

if len(sys.argv) < 2:
    sys.exit(__doc__)
BUSCA = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("CORPUS_PNCP", "dados/pncp")
os.makedirs(OUT, exist_ok=True)
EXT = {"docx", "xlsx", "pptx", "odt", "ods", "odp", "doc", "xls", "ppt", "rtf"}
LIMITE = {"docx": 250, "xlsx": 150, "pptx": 30, "odt": 60, "ods": 40, "odp": 10, "doc": 60, "xls": 60, "ppt": 10, "rtf": 20}
cont = {k: 0 for k in EXT}
meta = open(f"{OUT}/meta.jsonl", "a")


def req(url, method="GET", timeout=60):
    r = urllib.request.Request(url, method=method, headers={"User-Agent": "estacao-beta-lab"})
    return urllib.request.urlopen(r, timeout=timeout)


def nome_arquivo(resp):
    cd = resp.headers.get("Content-Disposition", "") or ""
    m = re.search(r"filename\*?=(?:UTF-8'')?\"?([^\";]+)", cd)
    return urllib.parse.unquote(m.group(1)) if m else ""


def guarda(nome, dados, origem):
    ext = nome.rsplit(".", 1)[-1].lower() if "." in nome else ""
    if ext not in EXT or cont[ext] >= LIMITE[ext] or len(dados) < 2000:
        return
    cont[ext] += 1
    rel = f"{ext}/{cont[ext]:04d}.{ext}"
    destino = f"{OUT}/{rel}"
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    open(destino, "wb").write(dados)
    meta.write(json.dumps({"arquivo": rel, "nome_original": nome, "origem": origem, "bytes": len(dados),
                           "sha256": hashlib.sha256(dados).hexdigest()}, ensure_ascii=False) + "\n")


def processa(r):
    base = f"https://pncp.gov.br/api/pncp/v1/orgaos/{r['orgao_cnpj']}/compras/{r['ano']}/{r['numero_sequencial']}/arquivos"
    try:
        lst = json.load(req(base))
    except Exception:
        return
    for a in lst:
        try:
            resp = req(a["url"], timeout=90)
            nome = nome_arquivo(resp)
            ext = nome.rsplit(".", 1)[-1].lower() if "." in nome else ""
            if ext == "zip":
                dados = resp.read(60_000_000)
                with zipfile.ZipFile(io.BytesIO(dados)) as z:
                    for zi in z.infolist():
                        if zi.file_size < 30_000_000:
                            guarda(zi.filename, z.read(zi), a["url"])
            elif ext in EXT:
                guarda(nome, resp.read(30_000_000), a["url"])
            resp.close()
        except Exception:
            continue


rows = [json.loads(l) for l in open(BUSCA)]
random.seed(int(os.environ.get("SEMENTE", "7")))
random.shuffle(rows)
alvo = [r for r in rows if r["esfera_id"] in ("M", "E")][:1500]
with cf.ThreadPoolExecutor(6) as ex:
    for i, _ in enumerate(ex.map(processa, alvo)):
        if i % 50 == 0:
            print(i, cont, flush=True)
        if cont["docx"] >= LIMITE["docx"] and cont["xlsx"] >= LIMITE["xlsx"]:
            break
print("fim", cont, flush=True)
