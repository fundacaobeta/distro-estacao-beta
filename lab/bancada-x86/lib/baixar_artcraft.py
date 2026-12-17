#!/usr/bin/env python3
"""Baixa os .deb x86_64 mais recentes (nightly ou estavel) dos quatro apps do ArtCraft e confere o sha256.

Uso: baixar_artcraft.py DESTINO [--canal nightly|estavel]
Fonte: releases publicas de github.com/storytold/{wordcraft,gridcraft,deckcraft,pdfcraft}, pela API publica (sem token).
Confere o sha256 contra o SHA256SUMS.txt da mesma release. Isso so detecta download corrompido; a assinatura
(.asc, chave release-signing-key.asc) NAO e verificada aqui. Escreve DESTINO/pacotes.json com tag e sha256.
Saida: uma linha por app: "OK app tag sha256" ou "FALHA app motivo". Codigo 1 se algum falhou.
"""
import hashlib
import json
import os
import sys
import urllib.request

APPS = ("wordcraft", "gridcraft", "deckcraft", "pdfcraft")
UA = {"User-Agent": "estacao-beta-bancada/1.0 (+https://github.com/fundacaobeta/distro-estacao-beta)"}


def get(url, binario=False):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        d = r.read()
    return d if binario else d.decode("utf-8", "replace")


def main(argv):
    if not argv:
        print(__doc__, file=sys.stderr)
        return 2
    dest = argv[0]
    canal = argv[argv.index("--canal") + 1] if "--canal" in argv else "nightly"
    os.makedirs(dest, exist_ok=True)
    out, ruim = {}, 0
    for app in APPS:
        try:
            rels = json.loads(get(f"https://api.github.com/repos/storytold/{app}/releases?per_page=30"))
            rels = [r for r in rels if not r.get("draft") and (r.get("prerelease") if canal == "nightly" else not r.get("prerelease"))]
            deb = soma = rel = None
            for r in rels:
                ativos = {a["name"]: a["browser_download_url"] for a in r["assets"]}
                d = [n for n in ativos if n.endswith("linux-x86_64.deb")]
                if d and "SHA256SUMS.txt" in ativos:
                    rel, deb, soma = r, d[0], ativos
                    break
            if not rel:
                raise RuntimeError(f"nenhuma release {canal} com .deb x86_64 e SHA256SUMS.txt")
            dados = get(soma[deb], binario=True)
            sha = hashlib.sha256(dados).hexdigest()
            sums = get(soma["SHA256SUMS.txt"])
            esperado = next((l.split()[0] for l in sums.splitlines() if l.strip().endswith(deb)), None)
            if esperado is None:
                raise RuntimeError("SHA256SUMS.txt nao lista o .deb")
            if esperado != sha:
                raise RuntimeError(f"sha256 diferente do SHA256SUMS.txt ({sha[:12]} != {esperado[:12]})")
            open(os.path.join(dest, f"{app}.deb"), "wb").write(dados)
            out[app] = {"tag": rel["tag_name"], "arquivo": deb, "sha256": sha}
            print(f"OK {app} {rel['tag_name']} {sha}")
        except Exception as e:  # noqa: BLE001
            ruim += 1
            print(f"FALHA {app} {e}")
    json.dump(out, open(os.path.join(dest, "pacotes.json"), "w"), indent=1)
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
