#!/usr/bin/env python3
"""Validador do esquema beta.bancada/v1 (so biblioteca padrao; Python 3.8+).

Uso:
  validar_bancada.py [--privacidade] [--resumo] [--exigir-ambiente] ARQUIVO.jsonl|DIRETORIO ...
  validar_bancada.py --texto ARQUIVO ...      so a verificacao de privacidade, em qualquer arquivo de texto

Regras: as de esquema/beta.bancada.v1.schema.json (conferidas em testes/ contra as constantes abaixo)
mais duas que o JSON Schema nao expressa bem:
  - cada arquivo de modulo comeca por uma linha tipo "ambiente" (--exigir-ambiente);
  - --privacidade rejeita e-mail, endereco MAC, caminho /home/<nome> ou /Users/<nome> de pessoa e
    enderecos IPv4 publicos em qualquer valor de texto.
Codigo de saida: 0 sem erros, 1 com erros, 2 uso errado.
"""
import json
import os
import re
import sys

ESQUEMA = "beta.bancada/v1"
TIPOS = ("ambiente", "teste", "medida")
RESULTADOS = ("ok", "falha", "pulado", "info", "humano")
MOTORES = ("docker", "podman", "ambos", "nenhum")
SECURE_BOOT = ("ativado", "desativado", "indisponivel", "desconhecido")
TPM = ("2.0", "1.2", "ausente")
RE_EXEC = re.compile(r"^[A-Za-z0-9._-]{1,64}$")
RE_MOD = re.compile(r"^(preparar|[0-9]{2}-[a-z0-9-]+)$")
RE_DATA = re.compile(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
RE_ID = re.compile(r"^[a-z0-9][a-z0-9._-]{0,99}$")
CAMPOS = {"esquema", "tipo", "execucao", "modulo", "data_utc", "ambiente", "teste", "descricao", "resultado",
          "esperado", "obtido", "motivo", "criterio", "passo", "evidencia", "nome", "valor", "unidade", "contexto"}
AMB_OBRIG = ("arquitetura", "kernel", "cpu_modelo", "nivel_x86_64", "ram_mb", "virtualizacao", "kvm", "motor",
             "distro", "uefi", "secure_boot", "tpm", "root", "systemd")
AMB_OPC = ("cpu_nucleos", "disco_livre_gb", "sessao_grafica")
MAXLEN = {"descricao": 400, "esperado": 400, "obtido": 600, "motivo": 400, "criterio": 400, "evidencia": 400, "unidade": 20}

# Privacidade
RE_EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")
RE_MAC = re.compile(r"(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:])")
RE_HOME = re.compile(r"/(?:home|Users)/([^/\s\"'<>]+)")
HOME_OK = {"comum", "ti", "betacomum", "betati", "<usuario>", "usuario", "NOME", "nome", "$USER", "%u"}
RE_IPV4 = re.compile(r"(?<![\w.-])(?:[0-9]{1,3}\.){3}[0-9]{1,3}(?![\w.-])")


def ipv4_publico(ip):
    p = [int(x) for x in ip.split(".")]
    if any(x > 255 for x in p):
        return False
    a, b = p[0], p[1]
    if a in (0, 10, 127) or (a == 172 and 16 <= b <= 31) or (a == 192 and b == 168) or (a == 169 and b == 254):
        return False
    if a >= 224:
        return False
    # faixas de documentacao (RFC 5737) e DNS publicos usados nos testes de rede
    if (a, b, p[2]) in ((192, 0, 2), (198, 51, 100), (203, 0, 113)):
        return False
    if ip in ("8.8.8.8", "1.1.1.1", "8.8.4.4", "1.0.0.1", "9.9.9.9"):
        return False
    return True


def achados_privacidade(texto):
    ach = []
    if RE_EMAIL.search(texto):
        ach.append("e-mail")
    if RE_MAC.search(texto):
        ach.append("endereco MAC")
    for m in RE_HOME.finditer(texto):
        if m.group(1) not in HOME_OK:
            ach.append("caminho de usuario (/home/<nome>)")
            break
    for m in RE_IPV4.finditer(texto):
        if ipv4_publico(m.group(0)):
            ach.append("IPv4 publico " + m.group(0))
            break
    return ach


def _strings(obj):
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, dict):
        for v in obj.values():
            yield from _strings(v)
    elif isinstance(obj, list):
        for v in obj:
            yield from _strings(v)


def _ehint(v):
    return isinstance(v, int) and not isinstance(v, bool)


def _ehnum(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def validar_ambiente(a, erros):
    if not isinstance(a, dict):
        erros.append("ambiente deve ser objeto")
        return
    for k in AMB_OBRIG:
        if k not in a:
            erros.append(f"ambiente: falta '{k}'")
    for k in a:
        if k not in AMB_OBRIG and k not in AMB_OPC:
            erros.append(f"ambiente: campo desconhecido '{k}'")
    for k in ("arquitetura", "kernel", "cpu_modelo", "virtualizacao", "distro"):
        if k in a and not isinstance(a[k], str):
            erros.append(f"ambiente.{k} deve ser texto")
    for k in ("kvm", "uefi", "root", "systemd", "sessao_grafica"):
        if k in a and not isinstance(a[k], bool):
            erros.append(f"ambiente.{k} deve ser booleano")
    if "nivel_x86_64" in a and not (_ehint(a["nivel_x86_64"]) and 0 <= a["nivel_x86_64"] <= 4):
        erros.append("ambiente.nivel_x86_64 deve ser inteiro de 0 a 4")
    for k in ("ram_mb", "cpu_nucleos", "disco_livre_gb"):
        if k in a and not (_ehint(a[k]) and a[k] >= 0):
            erros.append(f"ambiente.{k} deve ser inteiro >= 0")
    for k, dom in (("motor", MOTORES), ("secure_boot", SECURE_BOOT), ("tpm", TPM)):
        if k in a and a[k] not in dom:
            erros.append(f"ambiente.{k} fora de {list(dom)}")


def validar_linha(o):
    """Devolve a lista de erros de um objeto."""
    erros = []
    if not isinstance(o, dict):
        return ["a linha deve ser um objeto JSON"]
    for k in o:
        if k not in CAMPOS:
            erros.append(f"campo desconhecido '{k}'")
    for k in ("esquema", "tipo", "execucao", "modulo", "data_utc"):
        if k not in o:
            erros.append(f"falta '{k}'")
    if erros:
        return erros
    if o["esquema"] != ESQUEMA:
        erros.append(f"esquema deve ser '{ESQUEMA}'")
    if o["tipo"] not in TIPOS:
        erros.append(f"tipo fora de {list(TIPOS)}")
    if not (isinstance(o["execucao"], str) and RE_EXEC.match(o["execucao"])):
        erros.append("execucao invalida")
    if not (isinstance(o["modulo"], str) and RE_MOD.match(o["modulo"])):
        erros.append("modulo invalido (esperado NN-nome ou 'preparar')")
    if not (isinstance(o["data_utc"], str) and RE_DATA.match(o["data_utc"])):
        erros.append("data_utc deve ser AAAA-MM-DDTHH:MM:SSZ")
    for k, n in MAXLEN.items():
        if k in o and (not isinstance(o[k], str) or len(o[k]) > n):
            erros.append(f"'{k}' deve ser texto de ate {n} caracteres")
    tipo = o["tipo"]
    if tipo == "ambiente":
        if "ambiente" not in o:
            erros.append("tipo ambiente exige o objeto 'ambiente'")
        else:
            validar_ambiente(o["ambiente"], erros)
        for k in ("teste", "resultado", "nome", "valor"):
            if k in o:
                erros.append(f"'{k}' nao cabe em tipo ambiente")
    elif tipo == "teste":
        for k in ("teste", "descricao", "resultado"):
            if k not in o:
                erros.append(f"tipo teste exige '{k}'")
        if "teste" in o and not (isinstance(o["teste"], str) and RE_ID.match(o["teste"])):
            erros.append("teste: id invalido (minusculas, digitos, . _ -)")
        if "descricao" in o and not o["descricao"]:
            erros.append("descricao vazia")
        r = o.get("resultado")
        if "resultado" in o and r not in RESULTADOS:
            erros.append(f"resultado fora de {list(RESULTADOS)}")
        if r == "pulado" and not o.get("motivo"):
            erros.append("resultado 'pulado' exige 'motivo'")
        if r == "humano":
            if not o.get("criterio"):
                erros.append("resultado 'humano' exige 'criterio'")
            if not (_ehint(o.get("passo")) and o["passo"] >= 1):
                erros.append("resultado 'humano' exige 'passo' inteiro >= 1")
        if "passo" in o and not (_ehint(o["passo"]) and o["passo"] >= 1):
            erros.append("passo deve ser inteiro >= 1")
        for k in ("ambiente", "nome", "valor", "unidade", "contexto"):
            if k in o:
                erros.append(f"'{k}' nao cabe em tipo teste")
    elif tipo == "medida":
        for k in ("nome", "valor", "unidade"):
            if k not in o:
                erros.append(f"tipo medida exige '{k}'")
        if "nome" in o and not (isinstance(o["nome"], str) and RE_ID.match(o["nome"])):
            erros.append("nome: id invalido")
        if "valor" in o and not _ehnum(o["valor"]):
            erros.append("valor deve ser numero")
        if "unidade" in o and not isinstance(o["unidade"], str):
            erros.append("unidade deve ser texto")
        if "contexto" in o:
            c = o["contexto"]
            if not isinstance(c, dict) or any(not isinstance(v, (str, int, float, bool)) for v in c.values()):
                erros.append("contexto deve ser objeto com valores simples")
        for k in ("ambiente", "teste", "resultado"):
            if k in o:
                erros.append(f"'{k}' nao cabe em tipo medida")
    return erros


def _rejeita_const(c):
    raise ValueError("constante invalida no JSON: " + c)


def validar_arquivo(caminho, privacidade=False, exigir_ambiente=False):
    """Devolve (n_linhas, [mensagens de erro]) de um JSONL."""
    erros, n = [], 0
    primeira = True
    try:
        f = open(caminho, encoding="utf-8")
    except OSError as e:
        return 0, [f"{caminho}: {e}"]
    with f:
        try:
            linhas = f.read().split("\n")
        except UnicodeDecodeError as e:
            return 0, [f"{caminho}: nao e UTF-8 valido ({e})"]
    for i, bruta in enumerate(linhas, 1):
        if not bruta.strip():
            continue
        n += 1
        try:
            o = json.loads(bruta, parse_constant=_rejeita_const)
        except ValueError as e:
            erros.append(f"{caminho}:{i}: JSON invalido ({e})")
            primeira = False
            continue
        for e in validar_linha(o):
            erros.append(f"{caminho}:{i}: {e}")
        if primeira and exigir_ambiente and not (isinstance(o, dict) and o.get("tipo") == "ambiente"):
            erros.append(f"{caminho}:{i}: a primeira linha deve ser tipo 'ambiente'")
        primeira = False
        if privacidade:
            for s in _strings(o):
                for a in achados_privacidade(s):
                    erros.append(f"{caminho}:{i}: possivel dado pessoal: {a}")
    if n == 0:
        erros.append(f"{caminho}: arquivo vazio")
    return n, erros


def coletar(alvos):
    out = []
    for a in alvos:
        if os.path.isdir(a):
            for raiz, _d, arqs in sorted(os.walk(a)):
                out += [os.path.join(raiz, x) for x in sorted(arqs) if x.endswith(".jsonl")]
        else:
            out.append(a)
    return out


def verificar_texto(caminho):
    erros = []
    try:
        with open(caminho, encoding="utf-8", errors="replace") as f:
            for i, linha in enumerate(f, 1):
                for a in achados_privacidade(linha):
                    erros.append(f"{caminho}:{i}: possivel dado pessoal: {a}")
    except OSError as e:
        erros.append(f"{caminho}: {e}")
    return erros


def main(argv):
    opts = {a for a in argv if a.startswith("--")}
    alvos = [a for a in argv if not a.startswith("--")]
    desconhecidas = opts - {"--privacidade", "--resumo", "--exigir-ambiente", "--texto"}
    if desconhecidas or not alvos:
        print(__doc__, file=sys.stderr)
        return 2
    erros = []
    if "--texto" in opts:
        for a in alvos:
            erros += verificar_texto(a)
        for e in erros:
            print("ERRO", e)
        print("texto: ok" if not erros else f"texto: {len(erros)} achado(s)")
        return 1 if erros else 0
    arquivos = coletar(alvos)
    if not arquivos:
        print("nenhum .jsonl encontrado", file=sys.stderr)
        return 2
    total = 0
    cont = {r: 0 for r in RESULTADOS}
    for a in arquivos:
        n, e = validar_arquivo(a, "--privacidade" in opts, "--exigir-ambiente" in opts)
        total += n
        erros += e
        if "--resumo" in opts and not e:
            with open(a, encoding="utf-8") as f:
                for linha in f:
                    if linha.strip():
                        o = json.loads(linha)
                        if o.get("tipo") == "teste":
                            cont[o["resultado"]] += 1
    for e in erros:
        print("ERRO", e)
    if "--resumo" in opts:
        print("resumo: " + " ".join(f"{k}={v}" for k, v in cont.items()))
    print(f"validar_bancada: {len(arquivos)} arquivo(s), {total} linha(s), {len(erros)} erro(s)")
    return 1 if erros else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
