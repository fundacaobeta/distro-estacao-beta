#!/usr/bin/env python3
"""R5 (laboratorio/avaliacao-de-qualidade): numeros com evidencia.

Procura nos .md marcas `<!-- evidencia: <caminho> <chave>=<valor> -->`, abre o arquivo de resultado
versionado, calcula a chave e compara com o valor citado no texto.

Chave (expressao aritmetica sem rede nem eval):
  - caminho JSON/JSONL:  [3].pss_usuario_kib   a.b[0].c   [sessao=xfce,navegador=nenhum].pss_usuario_kib
    `[i]` indice, `[*]` todos, `[termo,termo]` filtro (lista de linhas), `.campo` extrai o campo
    (de cada linha, se for lista). Arquivos .csv e .tsv entram como lista de linhas.
    Termos do filtro: k=v, k=@outro_campo, k~@outro<=N (distancia absoluta), k<=N, k>=N, k<N, k>N.
  - regex no texto do log: re:/Queries per second:\\s+([\\d.]+)/   (o grupo 1, ou o trecho todo)
  - funcoes: media, soma, min, max, mediana, n (quantidade);  operadores + - * / e parenteses.
Valor:
  - `160`        confere se o calculado arredonda para 160 (tolerancia = meia unidade da ultima casa);
  - `160~1`     tolerancia absoluta;  `40~3%` tolerancia relativa;  `159..161` faixa;
  - texto nao numerico: igualdade de texto.

Saida: ferramentas/avaliacao/saida/evidencias.json. Codigo 1 se houver divergencia ou erro numa marca
(o avaliar.sh trata isso como aviso, que nao bloqueia). Com ferramentas/avaliacao/rastreio/numeros.yaml
lista tambem os numeros principais "sem evidencia" (nao ha arquivo de resultado versionado).
"""
import argparse
import ast
import csv
import json
import re
import statistics
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[3]
RE_MARCA = re.compile(r"<!--\s*evidencia:\s*(\S+)\s+(.+?)\s*-->")
RE_REGEX = re.compile(r"re:/((?:\\.|[^/\\])+)/")
RE_CAMINHO = re.compile(
    r"(?<![\w.\]])(?:\[[^\]]*\]|[A-Za-z_]\w*)(?:\.[A-Za-z_]\w*|\[[^\]]*\])*"
)
RE_SEG = re.compile(r"\[([^\]]*)\]|\.?([A-Za-z_]\w*)")
FUNCOES = {"media", "soma", "min", "max", "mediana", "n"}


class ErroEvidencia(Exception):
    pass


# --------------------------------------------------------------------------- arquivos
def carregar(caminho: Path):
    """Retorna (texto, dados). dados e None quando o arquivo nao e estruturado."""
    try:
        texto = caminho.read_text(encoding="utf-8", errors="replace")
    except OSError as e:
        raise ErroEvidencia(f"arquivo de resultado ausente: {caminho.name} ({e.strerror})")
    suf = caminho.suffix.lower()
    try:
        if suf == ".jsonl":
            return texto, [json.loads(l) for l in texto.splitlines() if l.strip()]
        if suf == ".json":
            return texto, json.loads(texto)
        if suf in (".csv", ".tsv"):
            leitor = csv.DictReader(texto.splitlines(), delimiter="\t" if suf == ".tsv" else ",")
            return texto, [{k: _numero(v) for k, v in l.items()} for l in leitor]
    except ValueError as e:
        raise ErroEvidencia(f"{caminho.name} nao e {suf[1:]} valido: {e}")
    return texto, None


def _numero(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return v


# --------------------------------------------------------------------------- caminhos
def _igual(a, b: str) -> bool:
    return str(a).lower() == b.lower() or (isinstance(a, (int, float)) and not isinstance(a, bool)
                                           and _como_float(b) == a)


def _como_float(s):
    try:
        return float(s)
    except ValueError:
        return None


def _campo(x, nome, expr):
    if nome not in x:
        raise ErroEvidencia(f"campo '{nome}' inexistente em alguma linha de {expr}")
    return x[nome]


def _termo(x, t, expr):
    """Termos do filtro: k=v, k=@outro_campo, k~@outro<=N (distancia), k<=N, k>=N, k<N, k>N."""
    m = re.fullmatch(r"(\w+)~@(\w+)(<=|<)(-?[\d.]+)", t)
    if m:
        a, b = _campo(x, m.group(1), expr), _campo(x, m.group(2), expr)
        if a is None or b is None:
            return False
        d, lim = abs(_num(a) - _num(b)), float(m.group(4))
        return d <= lim if m.group(3) == "<=" else d < lim
    m = re.fullmatch(r"(\w+)(<=|>=|<|>)(-?[\d.]+)", t)
    if m:
        a = x.get(m.group(1))  # linha sem o campo (ou com null) nao entra na comparacao
        if a is None or isinstance(a, bool) or not isinstance(a, (int, float)):
            return False
        lim = float(m.group(3))
        return {"<=": a <= lim, ">=": a >= lim, "<": a < lim, ">": a > lim}[m.group(2)]
    m = re.fullmatch(r"(\w+)=@(\w+)", t)
    if m:
        return _campo(x, m.group(1), expr) == _campo(x, m.group(2), expr)
    m = re.fullmatch(r"(\w+)=(.*)", t)
    if m:
        return m.group(1) in x and _igual(x[m.group(1)], m.group(2).strip())
    raise ErroEvidencia(f"filtro invalido [{t}] em {expr}")


def resolver(expr: str, dados):
    if dados is None:
        raise ErroEvidencia(f"'{expr}' precisa de arquivo JSON, JSONL, CSV ou TSV (use re:/.../ para log)")
    atual = dados
    for colchete, nome in RE_SEG.findall(expr):
        if nome:
            if isinstance(atual, dict):
                if nome not in atual:
                    raise ErroEvidencia(f"campo '{nome}' inexistente em {expr}")
                atual = atual[nome]
            elif isinstance(atual, list):
                try:
                    atual = [x[nome] for x in atual]
                except (KeyError, TypeError):
                    raise ErroEvidencia(f"campo '{nome}' inexistente em alguma linha de {expr}")
            else:
                raise ErroEvidencia(f"'{expr}': '{nome}' em valor que nao e objeto")
        else:
            if not isinstance(atual, list):
                raise ErroEvidencia(f"'{expr}': [{colchete}] em valor que nao e lista")
            if colchete == "*":
                continue
            if re.fullmatch(r"-?\d+", colchete):
                try:
                    atual = atual[int(colchete)]
                except IndexError:
                    raise ErroEvidencia(f"indice {colchete} fora da lista em {expr}")
                continue
            termos = [t.strip() for t in colchete.split(",") if t.strip()]
            if not termos:
                raise ErroEvidencia(f"filtro vazio [{colchete}] em {expr}")
            atual = [x for x in atual if isinstance(x, dict) and all(_termo(x, t, expr) for t in termos)]
    return atual


# --------------------------------------------------------------------------- expressao
def _num(x):
    if isinstance(x, list):
        if len(x) != 1:
            raise ErroEvidencia(f"a expressao tem {len(x)} valores onde se espera 1 (use media, soma ou n)")
        x = x[0]
    if isinstance(x, bool) or not isinstance(x, (int, float)):
        raise ErroEvidencia(f"valor nao numerico: {x!r}")
    return float(x)


def _lista(x):
    xs = x if isinstance(x, list) else [x]
    if any(isinstance(v, (list, dict)) for v in xs):
        raise ErroEvidencia("a funcao precisa de uma lista de numeros (falta .campo?)")
    return xs


def _funcao(nome, args):
    if len(args) != 1:
        raise ErroEvidencia(f"{nome}() recebe um argumento")
    a = args[0]
    if nome == "n":
        return float(len(a) if isinstance(a, list) else 1)
    vs = [_num(v) for v in _lista(a)]
    if not vs:
        raise ErroEvidencia(f"{nome}() de lista vazia (o filtro nao casou nenhuma linha)")
    return {"media": statistics.fmean, "soma": lambda v: float(sum(v)), "min": min, "max": max,
            "mediana": statistics.median}[nome](vs)


def _avaliar(no, ambiente):
    if isinstance(no, ast.Expression):
        return _avaliar(no.body, ambiente)
    if isinstance(no, ast.Constant) and isinstance(no.value, (int, float)) and not isinstance(no.value, bool):
        return float(no.value)
    if isinstance(no, ast.Name):
        if no.id not in ambiente:
            raise ErroEvidencia(f"nome desconhecido na chave: {no.id}")
        return ambiente[no.id]
    if isinstance(no, ast.UnaryOp) and isinstance(no.op, (ast.USub, ast.UAdd)):
        v = _num(_avaliar(no.operand, ambiente))
        return -v if isinstance(no.op, ast.USub) else v
    if isinstance(no, ast.BinOp) and isinstance(no.op, (ast.Add, ast.Sub, ast.Mult, ast.Div)):
        a, b = _num(_avaliar(no.left, ambiente)), _num(_avaliar(no.right, ambiente))
        if isinstance(no.op, ast.Add):
            return a + b
        if isinstance(no.op, ast.Sub):
            return a - b
        if isinstance(no.op, ast.Mult):
            return a * b
        if b == 0:
            raise ErroEvidencia("divisao por zero na chave")
        return a / b
    if isinstance(no, ast.Call) and isinstance(no.func, ast.Name) and no.func.id in FUNCOES and not no.keywords:
        return _funcao(no.func.id, [_avaliar(a, ambiente) for a in no.args])
    raise ErroEvidencia("expressao nao permitida na chave")


def calcular(chave: str, texto: str, dados):
    ambiente = {}

    def troca_regex(m):
        achou = re.search(m.group(1), texto, re.M)
        if not achou:
            raise ErroEvidencia(f"regex sem resultado no arquivo: {m.group(1)}")
        bruto = achou.group(1) if achou.groups() else achou.group(0)
        nome = f"_v{len(ambiente)}"
        ambiente[nome] = _numero(bruto.replace(",", ".")) if _como_float(bruto.replace(",", ".")) is not None else bruto
        return nome

    expr = RE_REGEX.sub(troca_regex, chave)

    def troca_caminho(m):
        if m.group(0) in FUNCOES and expr[m.end():m.end() + 1] == "(":
            return m.group(0)
        if m.group(0).startswith("_v") and m.group(0) in ambiente:
            return m.group(0)
        nome = f"_v{len(ambiente)}"
        ambiente[nome] = resolver(m.group(0), dados)
        return nome

    # RE_CAMINHO precisa ver a expressao original para o teste de "(" logo depois do nome
    expr = RE_CAMINHO.sub(troca_caminho, expr)
    try:
        arvore = ast.parse(expr.strip(), mode="eval")
    except SyntaxError:
        raise ErroEvidencia(f"chave mal formada: {chave}")
    r = _avaliar(arvore, ambiente)
    if isinstance(r, list) and len(r) == 1:
        r = r[0]
    return r


# --------------------------------------------------------------------------- valor citado
def comparar(calculado, valor: str):
    """Retorna (ok, descricao_do_esperado)."""
    valor = valor.strip()
    if isinstance(calculado, str):
        return calculado == valor, valor
    if isinstance(calculado, bool) or not isinstance(calculado, (int, float)):
        raise ErroEvidencia(f"a chave nao resultou em numero nem texto: {calculado!r}")
    faixa = re.fullmatch(r"(-?[\d.]+)\.\.(-?[\d.]+)", valor)
    if faixa:
        a, b = float(faixa.group(1)), float(faixa.group(2))
        return a <= calculado <= b, valor
    m = re.fullmatch(r"(-?\d+(?:\.(\d+))?)(?:~(\d+(?:\.\d+)?)(%?))?", valor)
    if not m:
        return str(calculado) == valor, valor
    esperado = float(m.group(1))
    if m.group(3) is not None:
        tol = float(m.group(3))
        if m.group(4):
            tol = abs(esperado) * tol / 100.0
    else:
        casas = len(m.group(2) or "")
        tol = 0.5 * 10 ** (-casas)
    return abs(calculado - esperado) <= tol + 1e-9, valor


# --------------------------------------------------------------------------- varredura
def arquivos_md(raiz: Path):
    try:
        out = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", "-z"], cwd=raiz,
                             capture_output=True, check=True).stdout.decode("utf-8", "replace")
        lista = [p for p in out.split("\0") if p]
    except (OSError, subprocess.CalledProcessError):
        lista = [str(p.relative_to(raiz)) for p in raiz.rglob("*.md")
                 if ".venv" not in p.parts and ".git" not in p.parts]
    return sorted(p for p in lista if p.endswith(".md") and not p.startswith((".venv/", "ferramentas/avaliacao/")))


def achar_marcas(raiz: Path):
    marcas = []
    for rel in arquivos_md(raiz):
        try:
            linhas = (raiz / rel).read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        cerca = False
        for i, linha in enumerate(linhas, 1):
            if linha.lstrip().startswith("```"):
                cerca = not cerca
                continue
            if cerca:
                continue
            sem_codigo = re.sub(r"`[^`]*`", "", linha)
            for m in RE_MARCA.finditer(sem_codigo):
                marcas.append({"arquivo": rel, "linha": i, "resultado": m.group(1), "marca": m.group(2)})
    return marcas


def verificar(raiz: Path, marca: dict):
    r = dict(marca)
    try:
        chave, sep, valor = marca["marca"].rpartition("=")
        if not sep or not chave.strip() or not valor.strip():
            raise ErroEvidencia("a marca precisa de <chave>=<valor>")
        if ".." in Path(marca["resultado"]).parts or Path(marca["resultado"]).is_absolute():
            raise ErroEvidencia("caminho do resultado deve ser relativo a raiz do repositorio")
        texto, dados = carregar(raiz / marca["resultado"])
        calc = calcular(chave.strip(), texto, dados)
        ok, esperado = comparar(calc, valor)
        r.update(calculado=round(calc, 4) if isinstance(calc, float) else calc, citado=esperado,
                 situacao="ok" if ok else "diverge")
    except ErroEvidencia as e:
        r.update(situacao="erro", motivo=str(e))
    return r


def verificar_numeros(raiz: Path, marcas):
    """Le numeros.yaml (opcional): lista dos numeros principais, com ou sem evidencia."""
    caminho = raiz / "ferramentas/avaliacao/rastreio/numeros.yaml"
    if not caminho.exists():
        return []
    try:
        import yaml
    except ImportError:
        return [{"id": "numeros.yaml", "situacao": "erro", "motivo": "PyYAML ausente"}]
    itens = (yaml.safe_load(caminho.read_text(encoding="utf-8")) or {}).get("numeros", [])
    res = []
    for it in itens:
        r = {"id": it.get("id"), "descricao": it.get("descricao"), "citado_em": it.get("arquivo")}
        if not it.get("arquivo") and it.get("situacao") == "sem":
            r.update(situacao="sem_evidencia", motivo=it.get("motivo", ""))  # numero ainda nao citado em texto
            res.append(r)
            continue
        try:
            linhas = (raiz / it["arquivo"]).read_text(encoding="utf-8").splitlines()
            alvo = [i for i, l in enumerate(linhas, 1) if it["trecho"] in l]
        except (OSError, KeyError):
            alvo = []
        if not alvo:
            r.update(situacao="citacao_nao_encontrada",
                     motivo="o trecho nao esta mais no arquivo; atualize numeros.yaml")
        else:
            r["linha"] = alvo[0]
            tem = any(m["arquivo"] == it["arquivo"] and m["linha"] in alvo for m in marcas)  # so p/ "marcado"
            if it.get("situacao") == "sem":
                r.update(situacao="sem_evidencia", motivo=it.get("motivo", ""))
            else:
                r["situacao"] = "ok" if tem else "falta_marca"
        res.append(r)
    return res


def gerar(raiz: Path):
    marcas = [verificar(raiz, m) for m in achar_marcas(raiz)]
    numeros = verificar_numeros(raiz, marcas)
    cont = {k: sum(1 for m in marcas if m["situacao"] == k) for k in ("ok", "diverge", "erro")}
    return {"modulo": "evidencias", "marcas": marcas, "numeros": numeros,
            "totais": {**cont, "marcas": len(marcas),
                       "sem_evidencia": sum(1 for n in numeros if n["situacao"] == "sem_evidencia"),
                       "numeros_com_problema": sum(1 for n in numeros
                                                   if n["situacao"] in ("falta_marca", "citacao_nao_encontrada"))}}


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--raiz", default=str(RAIZ))
    ap.add_argument("--saida", default=None)
    ap.add_argument("--quieto", action="store_true")
    a = ap.parse_args(argv)
    raiz = Path(a.raiz)
    res = gerar(raiz)
    saida = Path(a.saida) if a.saida else raiz / "ferramentas/avaliacao/saida/evidencias.json"
    saida.parent.mkdir(parents=True, exist_ok=True)
    saida.write_text(json.dumps(res, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not a.quieto:
        for m in res["marcas"]:
            if m["situacao"] == "ok":
                continue
            det = (f"calculado {m['calculado']} e texto {m['citado']}" if m["situacao"] == "diverge"
                   else m.get("motivo", ""))
            print(f"AVISO {m['situacao'].upper()}: {m['arquivo']}:{m['linha']} ({m['resultado']}) {det}")
        for n in res["numeros"]:
            if n["situacao"] != "ok":
                print(f"AVISO {n['situacao'].upper()}: {n['id']}: {n.get('descricao') or ''}"
                      f" [{n.get('citado_em')}] {n.get('motivo', '')}")
        t = res["totais"]
        print(f"evidencias: {t['marcas']} marca(s): {t['ok']} ok, {t['diverge']} divergem, {t['erro']} com erro; "
              f"{t['sem_evidencia']} numero(s) principal(is) sem evidencia")
    t = res["totais"]
    return 1 if (t["diverge"] or t["erro"]) else 0


if __name__ == "__main__":
    sys.exit(main())
