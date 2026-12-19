#!/usr/bin/env python3
"""Preenche as variaveis @@NOME@@ de um modelo de arquivo de resposta do kit Windows.

Uso:
  python3 renderizar.py MODELO SAIDA --var NOME=valor [--var ...] [--arquivo-vars ARQ]

- O valor vem de --var, de um arquivo NOME=valor (--arquivo-vars) ou do ambiente
  (variavel BETA_WIN_<NOME>). Prioridade: --var, arquivo, ambiente.
- Segredos (senha, blob de ingresso, chave) entram pelo ambiente ou por arquivo temporario
  fora do repositorio, nunca na linha de comando (a linha de comando aparece em ps/historico).
- Falha se sobrar variavel sem valor, se o valor for vazio ou se a SAIDA ficar dentro de
  um repositorio git.
- Modelos de nivel isolado (win7, xp) e o do Windows 10 exigem JUSTIFICATIVA_ID e DATA_SAIDA (AAAA-MM-DD,
  no futuro). Sem isso a midia nao e gerada.
"""
import argparse
import datetime
import os
import re
import sys
from xml.sax.saxutils import escape

PADRAO = re.compile(r"@@([A-Z0-9_]+)@@")


class ErroRender(Exception):
    pass


def variaveis_do_modelo(texto):
    """Nomes das variaveis usadas no texto, em ordem de aparicao e sem repetir."""
    vistos = []
    for nome in PADRAO.findall(texto):
        if nome not in vistos:
            vistos.append(nome)
    return vistos


def exige_saida(nomes):
    return "DATA_SAIDA" in nomes or "JUSTIFICATIVA_ID" in nomes


def valida_data_saida(valor, hoje=None):
    hoje = hoje or datetime.date.today()
    try:
        data = datetime.date.fromisoformat(valor)
    except ValueError:
        raise ErroRender("DATA_SAIDA deve ser AAAA-MM-DD: %r" % valor)
    if data <= hoje:
        raise ErroRender("DATA_SAIDA deve ficar no futuro: %s" % valor)


def renderiza(texto, valores, hoje=None, xml=False):
    nomes = variaveis_do_modelo(texto)
    faltam = [n for n in nomes if not valores.get(n)]
    if faltam:
        raise ErroRender("variaveis sem valor: " + ", ".join(faltam))
    if "DATA_SAIDA" in nomes:
        valida_data_saida(valores["DATA_SAIDA"], hoje)
    for nome in nomes:
        v = valores[nome]
        if "\n" in v or "\r" in v:
            raise ErroRender("valor de %s tem quebra de linha" % nome)
    # Em modelo XML, o valor entra escapado (senha com & ou < nao quebra o arquivo).
    conv = escape if xml else (lambda v: v)
    return PADRAO.sub(lambda m: conv(valores[m.group(1)]), texto)


def le_arquivo_vars(caminho):
    valores = {}
    with open(caminho, encoding="utf-8") as f:
        for n, linha in enumerate(f, 1):
            linha = linha.rstrip("\n")
            if not linha.strip() or linha.lstrip().startswith("#"):
                continue
            if "=" not in linha:
                raise ErroRender("%s:%d sem '='" % (caminho, n))
            k, v = linha.split("=", 1)
            valores[k.strip()] = v
    return valores


def dentro_de_repo_git(caminho):
    d = os.path.dirname(os.path.abspath(caminho))
    while True:
        if os.path.exists(os.path.join(d, ".git")):
            return True
        pai = os.path.dirname(d)
        if pai == d:
            return False
        d = pai


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("modelo")
    ap.add_argument("saida")
    ap.add_argument("--var", action="append", default=[], metavar="NOME=valor")
    ap.add_argument("--arquivo-vars")
    args = ap.parse_args(argv)
    try:
        with open(args.modelo, encoding="utf-8") as f:
            texto = f.read()
        valores = {}
        for nome in variaveis_do_modelo(texto):
            if "BETA_WIN_" + nome in os.environ:
                valores[nome] = os.environ["BETA_WIN_" + nome]
        if args.arquivo_vars:
            valores.update(le_arquivo_vars(args.arquivo_vars))
        for item in args.var:
            if "=" not in item:
                raise ErroRender("--var precisa de NOME=valor: %r" % item)
            k, v = item.split("=", 1)
            valores[k] = v
        if dentro_de_repo_git(args.saida):
            raise ErroRender("a saida contem segredos e nao pode ficar dentro de um repositorio git")
        saida = renderiza(texto, valores, xml=args.modelo.lower().endswith(".xml"))
        fd = os.open(args.saida, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(saida)
    except (ErroRender, OSError) as e:
        print("erro: %s" % e, file=sys.stderr)
        return 1
    print("gerado: %s" % args.saida)
    return 0


if __name__ == "__main__":
    sys.exit(main())
