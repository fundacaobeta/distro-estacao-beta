"""Biblioteca comum do inventario Beta: carga dos JSON, atributos derivados e regras.

Usada por consolidar.py e sortear_ondas.py. So biblioteca padrao (Python 3.8+).
Os atributos derivados (faixa de RAM, estrato, edicao sugerida) nao fazem parte do
JSON coletado: sao calculados aqui a partir das regras em regras.json, para que a
TI mude um limite sem recoletar o parque.
"""
import copy
import csv
import hashlib
import json
import os

ESQUEMA = "beta.inventario/v1"
AQUI = os.path.dirname(os.path.abspath(__file__))
REGRAS_PADRAO = os.path.join(AQUI, "regras.json")

# Tamanhos nominais de RAM em GB. A RAM medida pelo sistema fica abaixo do
# nominal (reserva de video integrado e de firmware), entao classificamos pelo
# maior tamanho nominal cujo limiar (nominal * tolerancia) a maquina alcanca.
TAMANHOS_NOMINAIS_GB = [1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 512]

COLUNAS_CSV = [
    "id_maquina", "fabricante", "modelo", "so_familia", "so_nome", "so_versao",
    "cpu_modelo", "cpu_nucleos", "cpu_nivel", "ram_mb", "ram_nominal_gb",
    "ram_faixa", "disco_tipo", "disco_total_gb", "firmware", "secure_boot",
    "tpm", "gpu_classe", "n_impressoras", "edicao_sugerida", "avisos",
]


def regras_padrao():
    with open(REGRAS_PADRAO, encoding="utf-8") as f:
        return json.load(f)


def carregar_regras(caminho=None):
    """Le regras.json (ou o arquivo dado) e completa chaves ausentes com o padrao."""
    base = regras_padrao()
    if caminho:
        with open(caminho, encoding="utf-8") as f:
            usuario = json.load(f)
        for chave, valor in usuario.items():
            if isinstance(valor, dict) and isinstance(base.get(chave), dict):
                base[chave].update(valor)
            else:
                base[chave] = valor
    return base


def copia(obj):
    return copy.deepcopy(obj)


# ---------------------------------------------------------------- carga

def listar_json(diretorio):
    achados = []
    for raiz, _dirs, arquivos in os.walk(diretorio):
        for nome in arquivos:
            if nome.lower().endswith(".json"):
                achados.append(os.path.join(raiz, nome))
    return sorted(achados)


def carregar_diretorio(diretorio, validar=True):
    """Devolve (registros, rejeitados, duplicados).

    registros: lista de dicts validos, um por id_maquina (vence o coletado_em mais novo).
    rejeitados: lista de (caminho, [erros]) para JSON ilegivel ou fora do esquema.
    duplicados: lista de id_maquina que apareceram mais de uma vez.
    """
    import validar as _validar  # import tardio: validar.py usa so a biblioteca padrao

    esquema = _validar.carregar_esquema() if validar else None
    por_id = {}
    rejeitados = []
    duplicados = []
    for caminho in listar_json(diretorio):
        try:
            with open(caminho, encoding="utf-8") as f:
                dado = json.load(f)
        except (OSError, ValueError) as exc:
            rejeitados.append((caminho, ["JSON ilegivel: %s" % exc]))
            continue
        if validar:
            erros = _validar.validar_dado(dado, esquema)
            if erros:
                rejeitados.append((caminho, erros))
                continue
        mid = dado.get("id_maquina")
        if mid in por_id:
            duplicados.append(mid)
            if dado.get("coletado_em", "") < por_id[mid].get("coletado_em", ""):
                continue
        por_id[mid] = dado
    registros = [por_id[k] for k in sorted(por_id)]
    return registros, rejeitados, sorted(set(duplicados))


def resumo_digest(ids):
    """Digest do conjunto de ids: identifica o inventario usado em um sorteio."""
    h = hashlib.sha256()
    for i in sorted(ids):
        h.update(i.encode("utf-8"))
        h.update(b"\n")
    return h.hexdigest()


# ---------------------------------------------------------------- derivados

def ram_nominal_gb(ram_mb, tolerancia):
    if ram_mb is None:
        return None
    nominal = TAMANHOS_NOMINAIS_GB[0]
    for tam in TAMANHOS_NOMINAIS_GB:
        if ram_mb >= tam * 1024 * tolerancia:
            nominal = tam
    return nominal


def faixa_por_cortes(valor, cortes, rotulos):
    """rotulos tem len(cortes)+1 itens. Valor <= corte[i] cai em rotulos[i]."""
    if valor is None:
        return "desconhecido"
    for corte, rotulo in zip(cortes, rotulos):
        if valor <= corte:
            return rotulo
    return rotulos[-1]


def rotulos_faixa(cortes):
    """[4, 8] -> ['<4 GB', '4-8 GB', '>8 GB']. Corte i e o limite superior inclusivo
    da faixa i+1; a primeira faixa e 'abaixo do primeiro corte' (exclusivo)."""
    r = ["<%d GB" % cortes[0]]
    for a, b in zip(cortes, cortes[1:]):
        r.append("%d-%d GB" % (a, b))
    r.append(">%d GB" % cortes[-1])
    return r


def ram_faixa(nominal_gb, cortes):
    """Faixas do relatorio: <4, 4-8, >8 (cortes configuraveis).

    <4 e estrito, 4-8 inclui 4 e 8, >8 e estrito."""
    if nominal_gb is None:
        return "desconhecido"
    rotulos = rotulos_faixa(cortes)
    if nominal_gb < cortes[0]:
        return rotulos[0]
    for i in range(len(cortes) - 1):
        if nominal_gb <= cortes[i + 1]:
            return rotulos[i + 1]
    return rotulos[-1]


def ram_estrato(nominal_gb, cortes):
    """Estrato de RAM para o sorteio: nominal <= corte[i]. Ex.: [2,4] -> ate_2gb,
    ate_4gb, acima_4gb."""
    if nominal_gb is None:
        return "desconhecido"
    for c in cortes:
        if nominal_gb <= c:
            return "ate_%dgb" % c
    return "acima_%dgb" % cortes[-1]


def cpu_estrato(nivel):
    if nivel is None:
        return "desconhecido"
    if nivel < 2:
        return "abaixo_v2"
    if nivel == 2:
        return "v2"
    return "v3_ou_mais"


def disco_tipo(discos):
    tipos = [d.get("tipo") for d in (discos or [])]
    if "SSD" in tipos:
        return "ssd"
    if "HDD" in tipos:
        return "hdd"
    return "desconhecido"


def gpu_classe(gpus):
    if not gpus:
        return "nenhuma"
    texto = " ".join(
        ("%s %s" % (g.get("fabricante") or "", g.get("modelo") or "")).lower() for g in gpus
    )
    # prioriza GPU dedicada quando ha mais de uma
    for chave, classe in (("nvidia", "nvidia"), ("amd", "amd"), ("radeon", "amd"),
                          ("ati ", "amd"), ("intel", "intel")):
        if chave in texto:
            return classe
    return "outra"


def tpm_rotulo(tpm):
    if not tpm or tpm.get("presente") is None:
        return "desconhecido"
    if not tpm["presente"]:
        return "ausente"
    return tpm.get("versao") or "presente"


def edicao_sugerida(attr, regras):
    """Edicao por RAM nominal, 64 bits e (opcional) SSD. Regra em regras.json.

    Resultados: Nao_suportada, Lite, Comum, Indefinida (dados faltando).
    A Escolar depende do uso, nao do hardware, e nao e inferida aqui."""
    r = regras["edicoes"]
    nominal = attr["ram_nominal_gb"]
    nivel = attr["cpu_nivel"]
    if nominal is None or nivel is None:
        return "Indefinida"
    if nivel < 1 or nominal < r["ram_min_lite_gb"]:
        return "Nao_suportada"
    if nivel < r["nivel_cpu_min_lite"]:
        return "Nao_suportada"
    if nominal < r["ram_min_comum_gb"]:
        return "Lite"
    if nivel < r["nivel_cpu_min_comum"]:
        return "Lite"
    if r["comum_exige_ssd"] and attr["disco_tipo"] != "ssd":
        return "Lite"
    return "Comum"


def atributos(reg, regras):
    """Atributos planos e derivados de um registro valido."""
    cpu = reg.get("cpu") or {}
    so = reg.get("so") or {}
    discos = reg.get("discos") or []
    nominal = ram_nominal_gb(reg.get("ram_mb"), regras["ram_tolerancia"])
    nivel = cpu.get("nivel_x86_64")
    if cpu.get("cpu_64bits") is False:
        nivel = 0
    a = {
        "id_maquina": reg["id_maquina"],
        "fabricante": reg.get("fabricante") or "",
        "modelo": reg.get("modelo") or "",
        "so_familia": so.get("familia") or "",
        "so_nome": so.get("nome") or "",
        "so_versao": so.get("versao") or "",
        "cpu_modelo": cpu.get("modelo") or "",
        "cpu_nucleos": cpu.get("nucleos_logicos"),
        "cpu_nivel": nivel,
        "ram_mb": reg.get("ram_mb"),
        "ram_nominal_gb": nominal,
        "ram_faixa": ram_faixa(nominal, regras["faixas_ram_gb"]),
        "disco_tipo": disco_tipo(discos),
        "disco_total_gb": sum((d.get("tamanho_gb") or 0) for d in discos),
        "firmware": (reg.get("firmware") or "desconhecido"),
        "secure_boot": {True: "sim", False: "nao"}.get(reg.get("secure_boot"), "desconhecido"),
        "tpm": tpm_rotulo(reg.get("tpm")),
        "gpu_classe": gpu_classe(reg.get("gpus")),
        "n_impressoras": len(reg.get("impressoras") or []),
        "avisos": ";".join(reg.get("avisos") or []),
    }
    a["ram_estrato"] = ram_estrato(nominal, regras["estratos_ram_gb"])
    a["cpu_estrato"] = cpu_estrato(nivel)
    a["disco_estrato"] = a["disco_tipo"]
    a["firmware_estrato"] = a["firmware"].lower()
    a["tpm_estrato"] = a["tpm"]
    a["gpu_estrato"] = a["gpu_classe"]
    a["so_estrato"] = a["so_familia"] or "desconhecido"
    a["edicao_sugerida"] = edicao_sugerida(a, regras)
    return a


# Dimensoes de estrato aceitas por sortear_ondas.py: nome curto -> atributo.
DIMENSOES = {
    "ram": "ram_estrato",
    "cpu": "cpu_estrato",
    "disco": "disco_estrato",
    "firmware": "firmware_estrato",
    "tpm": "tpm_estrato",
    "gpu": "gpu_estrato",
    "so": "so_estrato",
}


def escrever_csv(caminho, linhas, colunas):
    with open(caminho, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=colunas, extrasaction="ignore")
        w.writeheader()
        for l in linhas:
            w.writerow({c: ("" if l.get(c) is None else l.get(c)) for c in colunas})

