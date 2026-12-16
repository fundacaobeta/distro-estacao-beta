#!/usr/bin/env python3
"""Baixa as fontes substitutas do Zorin nos commits fixados em fontes.json.

Uso:
  baixar_fontes.py --dest DIR [--gerar-sha256]

Sem --gerar-sha256, confere cada arquivo contra SHA256SUMS (ao lado deste
script, em ../SHA256SUMS) e falha se algo divergir.
Os binarios nao sao versionados no repositorio: so a URL, o commit e o sha256.
Requer o `gh` autenticado (leitura) e `curl` (para objetos Git LFS).
"""
import argparse, hashlib, json, os, subprocess, sys, urllib.parse

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)


def baixar(item, caminho):
    repo, commit = item["repo"], item["commit"]
    ref = urllib.parse.quote(commit)
    url = f"repos/{repo}/contents/{urllib.parse.quote(caminho)}?ref={ref}"
    dados = subprocess.run(["gh", "api", "-H", "Accept: application/vnd.github.raw", url],
                           check=True, capture_output=True).stdout
    if dados.startswith(b"version https://git-lfs.github.com/spec/v1"):
        # ponteiro LFS: o conteudo real vem de media.githubusercontent.com
        murl = f"https://media.githubusercontent.com/media/{repo}/{commit}/{urllib.parse.quote(caminho)}"
        dados = subprocess.run(["curl", "-fsSL", murl], check=True, capture_output=True).stdout
    return dados


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dest", required=True)
    ap.add_argument("--manifesto", default=os.path.join(RAIZ, "fontes.json"))
    ap.add_argument("--sha256", default=os.path.join(RAIZ, "SHA256SUMS"))
    ap.add_argument("--gerar-sha256", action="store_true")
    a = ap.parse_args()
    esperado = {}
    if not a.gerar_sha256:
        for linha in open(a.sha256):
            h, _, n = linha.strip().partition("  ")
            esperado[n] = h
    saida, erros = [], 0
    for item in json.load(open(a.manifesto)):
        for caminho in item["arquivos"] + item["licencas"]:
            nome = f'{item["id"]}/{os.path.basename(caminho)}'
            dados = baixar(item, caminho)
            h = hashlib.sha256(dados).hexdigest()
            destino = os.path.join(a.dest, nome)
            os.makedirs(os.path.dirname(destino), exist_ok=True)
            open(destino, "wb").write(dados)
            saida.append(f"{h}  {nome}")
            if not a.gerar_sha256 and esperado.get(nome) != h:
                print(f"DIVERGE {nome}: {h} != {esperado.get(nome)}", file=sys.stderr)
                erros += 1
    if a.gerar_sha256:
        open(a.sha256, "w").write("\n".join(sorted(saida, key=lambda s: s.split("  ")[1])) + "\n")
    print(f"{len(saida)} arquivos, {erros} divergencias")
    sys.exit(1 if erros else 0)


main()
