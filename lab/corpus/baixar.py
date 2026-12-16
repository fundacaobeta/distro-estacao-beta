#!/usr/bin/env python3
"""Reconstrói o corpus de documentos a partir dos manifestos e confere o sha256 de cada arquivo.

Uso:   baixar.py [--destino DIR] [--manifesto CSV ...] [--grupo pncp|poi] [--ext docx,xlsx]
                 [--limite N] [--so-conferir]
  --destino      diretório do corpus (padrão: ./dados, ou a variável CORPUS); recebe pncp/<ext>/... e poi/<ext>/...
  --manifesto    um ou mais CSV (padrão: manifesto-pncp.csv e manifesto-poi.csv ao lado deste script)
  --grupo, --ext filtram as linhas; --limite N baixa só as N primeiras linhas após o filtro (teste rápido)
  --so-conferir  não baixa; só confere os arquivos que já existem em --destino
Saída: uma linha por arquivo (ok, ja-existe, falha-sha256, falha-download, sem-origem) e um resumo.
Código de saída: 0 se nenhum arquivo falhou na conferência ou no download; 1 caso contrário.
Anexos do PNCP que vieram de um .zip: o arquivo é extraído do zip pelo nome_original e conferido pelo sha256.
Um arquivo só é gravado se o sha256 bate. Os documentos não são versionados (ver README)."""
import argparse, csv, hashlib, io, os, sys, time, urllib.request, zipfile

AQUI = os.path.dirname(os.path.abspath(__file__))
UA = "estacao-beta-lab/0.1 (corpus; +https://github.com/fundacaobeta/distro-estacao-beta)"


def sha(dados):
    return hashlib.sha256(dados).hexdigest()


def baixa(url, tentativas=4):
    for i in range(tentativas):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=90) as r:
                return r.read(80_000_000)
        except Exception as e:  # rede instável: espera crescente
            erro = e
            time.sleep(2 * (i + 1))
    raise RuntimeError(str(erro))


def extrai(corpo, linha):
    """Devolve os bytes esperados: o próprio corpo ou o membro do zip com o nome_original."""
    if sha(corpo) == linha["sha256"]:
        return corpo
    try:
        with zipfile.ZipFile(io.BytesIO(corpo)) as z:
            if linha["nome_original"] in z.namelist():
                dados = z.read(linha["nome_original"])
                if sha(dados) == linha["sha256"]:
                    return dados
    except zipfile.BadZipFile:
        pass
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--destino", default=os.environ.get("CORPUS", "dados"))
    ap.add_argument("--manifesto", action="append")
    ap.add_argument("--grupo", choices=["pncp", "poi"])
    ap.add_argument("--ext")
    ap.add_argument("--limite", type=int)
    ap.add_argument("--so-conferir", action="store_true")
    a = ap.parse_args()
    manifs = a.manifesto or [os.path.join(AQUI, "manifesto-pncp.csv"), os.path.join(AQUI, "manifesto-poi.csv")]
    exts = set(a.ext.split(",")) if a.ext else None
    linhas = []
    for m in manifs:
        with open(m, newline="", encoding="utf-8") as f:
            linhas += list(csv.DictReader(f))
    if a.grupo:
        linhas = [l for l in linhas if l["arquivo"].startswith(a.grupo + "/")]
    if exts:
        linhas = [l for l in linhas if l["arquivo"].rsplit(".", 1)[-1].lower() in exts]
    if a.limite:
        linhas = linhas[:a.limite]
    cache, cont = {}, {}
    for l in linhas:
        dest = os.path.join(a.destino, l["arquivo"])
        if not os.path.abspath(dest).startswith(os.path.abspath(a.destino) + os.sep):  # manifesto não escreve fora do destino
            sys.exit("caminho fora do destino no manifesto: " + l["arquivo"])
        if os.path.exists(dest):
            with open(dest, "rb") as f:
                ok = sha(f.read()) == l["sha256"]
            estado = "ja-existe" if ok else "falha-sha256"
        elif a.so_conferir:
            estado = "ausente"
        elif not l["origem_url"]:
            estado = "sem-origem"
        else:
            try:
                u = l["origem_url"]
                if u not in cache:
                    cache = {u: baixa(u)}  # guarda só a última URL (vários arquivos podem sair do mesmo zip)
                dados = extrai(cache[u], l)
                if dados is None:
                    estado = "falha-sha256"
                else:
                    os.makedirs(os.path.dirname(dest), exist_ok=True)
                    with open(dest, "wb") as f:
                        f.write(dados)
                    estado = "ok"
            except Exception as e:
                estado = "falha-download"
                print("  erro:", e, file=sys.stderr)
        cont[estado] = cont.get(estado, 0) + 1
        print(estado, l["arquivo"])
    print("resumo", dict(sorted(cont.items())))
    sys.exit(1 if cont.get("falha-sha256") or cont.get("falha-download") else 0)


main()
