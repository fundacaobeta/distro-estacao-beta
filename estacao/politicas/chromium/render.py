#!/usr/bin/env python3
"""Renderiza as politicas do Chromium da Estacao Beta.

Junta a camada comum com a camada da edicao (lite, comum, escolar ou workstation),
troca as variaveis do tenant e grava arquivos JSON disjuntos, mais o
initial_preferences e o arquivo de origem (R4 e R15 da spec
estacao/navegador-gerenciado).

Marcas nos modelos:
  {{VAR}}     obrigatoria; erro se faltar ou estiver vazia
  {{?VAR}}    opcional; a chave inteira some se faltar ou estiver vazia
  {{@VAR}}    dentro de lista: vira um item por valor da lista "a,b,c"
  {{@?VAR}}   igual, e a chave some se a lista ficar vazia
VAR especial WEBAPPS: lista montada de catalogo-webapps.json a partir de
BETA_WEBAPPS (ex.: "m365,google").

Saida deterministica: mesma entrada, mesmos bytes.
Uso: render.py --edicao escolar --vars exemplo.env --saida DIR
"""
import argparse
import json
import os
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
MARCA = re.compile(r"\{\{(@?\??)([A-Z0-9_]+)\}\}")


class Erro(Exception):
    pass


def ler_env(caminho):
    valores = {}
    if caminho:
        with open(caminho, encoding="utf-8") as f:
            for n, linha in enumerate(f, 1):
                linha = linha.strip()
                if not linha or linha.startswith("#"):
                    continue
                if "=" not in linha:
                    raise Erro(f"{caminho}:{n}: esperado CHAVE=valor")
                k, v = linha.split("=", 1)
                valores[k.strip()] = v.strip()
    for k, v in os.environ.items():  # o ambiente vence o arquivo
        if k.startswith("BETA_"):
            valores[k] = v
    return valores


def montar_webapps(valores, catalogo):
    itens = []
    for nome in [x.strip() for x in valores.get("BETA_WEBAPPS", "").split(",") if x.strip()]:
        if nome not in catalogo or nome.startswith("_"):
            raise Erro(f"BETA_WEBAPPS: '{nome}' nao existe no catalogo")
        itens.extend(catalogo[nome])
    return itens


class Contexto:
    def __init__(self, valores, webapps):
        self.v = valores
        self.webapps = webapps
        self.usadas = set()

    def lista(self, var):
        if var == "WEBAPPS":
            return list(self.webapps)
        self.usadas.add(var)
        bruto = self.v.get(var, "")
        return [x.strip() for x in bruto.split(",") if x.strip()]

    def texto(self, s):
        """Devolve (valor, omitir). Valor e str."""
        omitir = False

        def troca(m):
            nonlocal omitir
            flag, var = m.group(1), m.group(2)
            if "@" in flag:
                raise Erro(f"{{{{@{var}}}}} so vale como item de lista")
            self.usadas.add(var)
            val = self.v.get(var, "")
            if val == "":
                if "?" in flag:
                    omitir = True
                    return ""
                raise Erro(f"variavel obrigatoria sem valor: {var}")
            return val

        return MARCA.sub(troca, s), omitir

    def valor(self, v):
        """Renderiza um valor. Devolve (valor, omitir)."""
        if isinstance(v, str):
            return self.texto(v)
        if isinstance(v, list):
            saida = []
            for item in v:
                if isinstance(item, str):
                    m = MARCA.fullmatch(item)
                    if m and "@" in m.group(1):
                        saida.extend(self.lista(m.group(2)))
                        continue
                r, omitir = self.valor(item)
                if omitir:
                    raise Erro("marca opcional '?' so vale em valor de chave, nao dentro de lista")
                saida.append(r)
            return saida, False
        if isinstance(v, dict):
            saida = {}
            for k, x in v.items():
                r, omitir = self.valor(x)
                if not omitir:
                    saida[k] = r
            return saida, False
        return v, False


def renderizar_politicas(caminho, ctx):
    with open(caminho, encoding="utf-8") as f:
        modelo = json.load(f)
    saida = {}
    for chave, v in modelo.items():
        r, omitir = ctx.valor(v)
        # chave com lista "{{@?VAR}}" vazia some
        if isinstance(v, list) and len(v) == 1 and isinstance(v[0], str):
            m = MARCA.fullmatch(v[0])
            if m and m.group(1) == "@?" and r == []:
                omitir = True
        if not omitir:
            saida[chave] = r
    return saida


def gravar(caminho, dados):
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dados, f, indent=2, sort_keys=True, ensure_ascii=False)
        f.write("\n")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--edicao", required=True, choices=["lite", "comum", "escolar", "workstation"])
    ap.add_argument("--vars", help="arquivo CHAVE=valor (o ambiente BETA_* vence)")
    ap.add_argument("--saida", required=True, help="diretorio de saida")
    ap.add_argument("--modelos", default=AQUI, help="diretorio chromium/ com os modelos")
    a = ap.parse_args(argv)

    try:
        valores = ler_env(a.vars)
        with open(os.path.join(a.modelos, "catalogo-webapps.json"), encoding="utf-8") as f:
            catalogo = json.load(f)
        ctx = Contexto(valores, montar_webapps(valores, catalogo))

        camadas = []  # (rotulo, prefixo de nome, caminho)
        for nome in sorted(os.listdir(os.path.join(a.modelos, "camada-comum"))):
            if nome.endswith(".json"):
                camadas.append(("camada-comum", "", os.path.join(a.modelos, "camada-comum", nome)))
        pasta_ed = os.path.join(a.modelos, "edicoes", a.edicao)
        for nome in sorted(os.listdir(pasta_ed)):
            if nome.endswith(".json"):
                camadas.append((f"edicao:{a.edicao}", "5", os.path.join(pasta_ed, nome)))

        dono = {}
        origem = {}
        for rotulo, prefixo, caminho in camadas:
            base = os.path.basename(caminho)
            destino = (prefixo + base[1:]) if prefixo else base
            pol = renderizar_politicas(caminho, ctx)
            for k in pol:
                if k in dono:
                    raise Erro(f"politica repetida: {k} em {dono[k]} e {destino}")
                dono[k] = destino
                origem[k] = {"arquivo": destino, "camada": rotulo}
            if pol:
                gravar(os.path.join(a.saida, "managed", destino), pol)

        with open(os.path.join(a.modelos, "initial_preferences.json"), encoding="utf-8") as f:
            ini = json.load(f)
        ini, _ = ctx.valor(ini)
        gravar(os.path.join(a.saida, "initial_preferences"), ini)
        gravar(os.path.join(a.saida, "navegador.origem.json"),
               {"edicao": a.edicao, "politicas": origem})
    except Erro as e:
        print(f"erro: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
