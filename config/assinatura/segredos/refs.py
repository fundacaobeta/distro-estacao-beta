#!/usr/bin/env python3
"""Referencias `sops://` do tenant: traduz, confere e lista (so biblioteca padrao + PyYAML).

Convencao (config/assinatura/README.md):
    sops://ARQUIVO/CHAVE[/SUBCHAVE...]  ->  segredos/ARQUIVO.sops.yaml, chave CHAVE[.SUBCHAVE]

    refs.py caminho REF            imprime `ARQUIVO.sops.yaml` e o caminho no formato do `sops set`
    refs.py checar TENANT_DIR      confere que cada referencia do tenant existe e esta cifrada

`checar` NAO decifra nada (nao precisa da chave privada): o SOPS deixa os nomes das chaves em
claro e cifra so os valores, entao da para provar a estrutura sem acesso ao segredo.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

SEGMENTO = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")
PREFIXO = "sops://"


class ErroRef(Exception):
    pass


def analisar(ref: str) -> tuple[str, list[str]]:
    if not isinstance(ref, str) or not ref.startswith(PREFIXO):
        raise ErroRef(f"nao e uma referencia sops://: {ref!r}")
    partes = ref[len(PREFIXO):].split("/")
    if len(partes) < 2 or not all(SEGMENTO.match(p) for p in partes):
        raise ErroRef(f"referencia invalida (use sops://arquivo/chave, so letras, numeros, - e _): {ref!r}")
    return f"{partes[0]}.sops.yaml", partes[1:]


def caminho_sops(chave: list[str]) -> str:
    return "".join(f'["{c}"]' for c in chave)


def coletar_refs(raiz: Path) -> dict[str, list[str]]:
    """ref -> [onde aparece]. Varre tenant.yaml, secretarias/ e maquinas/ (nao segredos/)."""
    import yaml

    achados: dict[str, list[str]] = {}

    def andar(obj, onde):
        if isinstance(obj, dict):
            for k, v in obj.items():
                andar(v, f"{onde}.{k}")
        elif isinstance(obj, list):
            for i, v in enumerate(obj):
                andar(v, f"{onde}[{i}]")
        elif isinstance(obj, str) and obj.startswith(PREFIXO):
            achados.setdefault(obj, []).append(onde)

    arquivos = [raiz / "tenant.yaml"] + sorted((raiz / "secretarias").glob("*.yaml")) + sorted((raiz / "maquinas").glob("*.yaml"))
    for arq in arquivos:
        if arq.is_file():
            andar(yaml.safe_load(arq.read_text(encoding="utf-8")), arq.relative_to(raiz).as_posix())
    return achados


def _folhas(obj, caminho=()):
    if isinstance(obj, dict):
        for k, v in obj.items():
            yield from _folhas(v, caminho + (k,))
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from _folhas(v, caminho + (str(i),))
    else:
        yield caminho, obj


def conferir_arquivo(arq: Path) -> tuple[list[str], dict]:
    """Erros de estrutura do arquivo cifrado e o documento lido."""
    import yaml

    erros: list[str] = []
    try:
        doc = yaml.safe_load(arq.read_text(encoding="utf-8"))
    except yaml.YAMLError as e:
        return [f"{arq.name}: YAML invalido ({e})"], {}
    if not isinstance(doc, dict) or "sops" not in doc:
        return [f"{arq.name}: sem o bloco `sops`; o arquivo esta em texto claro (rode `sops encrypt`)"], {}
    meta = doc["sops"]
    if not meta.get("mac"):
        erros.append(f"{arq.name}: sem MAC do SOPS (arquivo alterado ou incompleto)")
    destinatarios = meta.get("age") or []
    outros = [k for k in ("kms", "gcp_kms", "azure_kv", "hc_vault", "pgp") if meta.get(k)]
    if outros:
        erros.append(f"{arq.name}: destinatarios fora de age ({', '.join(outros)}); o contrato so aceita age")
    if not destinatarios:
        erros.append(f"{arq.name}: nenhum destinatario age")
    for caminho, valor in _folhas({k: v for k, v in doc.items() if k != "sops"}):
        if any(str(c).endswith("_unencrypted") for c in caminho):
            continue
        if not (isinstance(valor, str) and valor.startswith("ENC[")):
            erros.append(f"{arq.name}: o valor em {'.'.join(map(str, caminho))} nao esta cifrado")
    return erros, doc


def checar(raiz: Path) -> list[str]:
    erros: list[str] = []
    pasta = raiz / "segredos"
    if pasta.is_dir():
        for arq in sorted(pasta.iterdir()):
            if arq.is_file() and not arq.name.endswith(".sops.yaml") and arq.name not in (".gitkeep", "LEIAME.md"):
                erros.append(f"segredos/{arq.name}: arquivo fora do padrao *.sops.yaml (pode estar em claro)")
    cache: dict[str, tuple[list[str], dict]] = {}
    for ref, onde in sorted(coletar_refs(raiz).items()):
        try:
            nome, chave = analisar(ref)
        except ErroRef as e:
            erros.append(f"{onde[0]}: {e}")
            continue
        arq = pasta / nome
        if not arq.is_file():
            erros.append(f"{onde[0]}: {ref} aponta para segredos/{nome}, que nao existe")
            continue
        if nome not in cache:
            e, doc = conferir_arquivo(arq)
            cache[nome] = (e, doc)
            erros += e
        doc = cache[nome][1]
        atual = doc
        for c in chave:
            atual = atual.get(c) if isinstance(atual, dict) else None
        if atual is None:
            erros.append(f"{onde[0]}: {ref}: a chave {'.'.join(chave)} nao existe em segredos/{nome}")
    return erros


def main(argv=None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    try:
        if len(argv) == 2 and argv[0] == "caminho":
            nome, chave = analisar(argv[1])
            print(nome)
            print(caminho_sops(chave))
            return 0
        if len(argv) == 2 and argv[0] == "checar":
            erros = checar(Path(argv[1]))
            for e in erros:
                print(f"ERRO: {e}", file=sys.stderr)
            if not erros:
                print(f"OK: {len(coletar_refs(Path(argv[1])))} referencia(s) sops:// conferida(s)")
            return 1 if erros else 0
    except ErroRef as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 1
    print(__doc__, file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
