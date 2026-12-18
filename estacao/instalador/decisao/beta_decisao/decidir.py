"""Nucleo da decisao: hardware + resposta (perfil) + tenant -> manifesto beta.instalacao/v1.

Funcao pura (sem rede, sem disco, sem relogio, exceto `gerado_em` informado ou o UTC atual).
Quem escolhe o PERFIL e a TI (pergunta, com PIN) ou o pre-cadastro. O tenant/endpoint so diz
ONDE esta o servidor do orgao: nenhum campo vindo dele altera perfil, modulos ou edicao.
"""
import copy
import datetime as dt
import hashlib
import json
import re
from pathlib import Path
from urllib.parse import urlparse

import yaml

from . import hardware
from .catalogo import DESKTOP_WORKSTATION, EDICOES
from .erros import ErroDecisao

ESQUEMA = "beta.instalacao/v1"
VIAS = ("pergunta", "precadastro")
DESCOBERTAS = ("serie", "token", "dhcp", "manual")
GRAVIDADES = ("bloqueio", "aviso", "info")
# RFC 2132 (secao 2): opcoes 128 a 254 sao "site-specific" (uso local); 0, 255 e 1-127 tem
# significado padrao. Antes o plano falava em 224-254, faixa de outro RFC (nao verificado).
DHCP_OPCAO_PRIVADA = (128, 254)


def validar_dhcp_opcao(opcao):
    """Numero da opcao DHCP que carrega o endpoint de implantacao: inteiro de 128 a 254."""
    if isinstance(opcao, bool) or not isinstance(opcao, int) or not DHCP_OPCAO_PRIVADA[0] <= opcao <= DHCP_OPCAO_PRIVADA[1]:
        raise ErroDecisao("opcao DHCP %r fora da faixa de uso local do RFC 2132 (%d a %d)" % ((opcao,) + DHCP_OPCAO_PRIVADA), "dhcp_opcao_invalida")
    return opcao


def json_canonico(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def hash_configuracao(configuracao):
    return hashlib.sha256(json_canonico(configuracao)).hexdigest()


def agora_utc():
    return dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


# ---------------------------------------------------------------- tenant

def carregar_tenant(diretorio, endpoint=None):
    """Le so os campos de identificacao de <tenant>/tenant.yaml. Nada de segredo."""
    doc = yaml.safe_load(Path(diretorio, "tenant.yaml").read_text(encoding="utf-8"))
    return {
        "orgao": doc["orgao"],
        "ibge": str(doc.get("ibge", "")),
        "esfera": doc.get("esfera"),
        "dominio": doc.get("dominio"),
        "canal": (doc.get("nucleo") or {}).get("canal"),
        "nucleo_versao": str((doc.get("nucleo") or {}).get("versao", "")),
        "endpoint_implantacao": endpoint,
    }


def endpoint_confere(endpoint, dominio):
    """HTTPS e host dentro do dominio do tenant. Barra DHCP falso que aponta para fora."""
    try:
        u = urlparse(endpoint)
    except ValueError:
        return False
    host = (u.hostname or "").lower()
    d = (dominio or "").lower()
    return u.scheme == "https" and bool(d) and (host == d or host.endswith("." + d))


# ---------------------------------------------------------------- edicao

def sugerir_edicao_hardware(hw, regras):
    """Lite ou Comum so pelo hardware (R1, R15). Devolve (edicao, motivos)."""
    r = regras["edicao"]
    motivos = []
    if (hw["ram_nominal_gb"] or 0) < r["lite_se_ram_nominal_abaixo_gb"]:
        motivos.append("ram_abaixo_de_%dgb" % r["lite_se_ram_nominal_abaixo_gb"])
    if (hw["cpu_nivel"] or 0) < r["cpu_nivel_min_comum"]:
        motivos.append("cpu_abaixo_de_v%d" % r["cpu_nivel_min_comum"])
    gl = hw["gl_por_hardware"]
    if r["lite_sem_gl_por_hardware"] and (gl is False or (gl is None and hw["n_gpus"] == 0)):
        motivos.append("sem_gl_por_hardware")
    return ("lite" if motivos else "comum"), motivos


def workstation_atende(perfil, hw, regras):
    """True se o hardware leva a Workstation para este perfil: RAM nominal de 16 GB ou mais, a GPU que o
    perfil exige (dedicada: tem de ser reconhecida como dedicada; integrada: qualquer GPU) e o desktop da Comum."""
    ram = hw["ram_nominal_gb"]
    if ram is None or ram < regras["edicao"]["workstation_ram_nominal_min_gb"]:
        return False
    if sugerir_edicao_hardware(hw, regras)[0] != "comum":
        return False
    gpu = perfil["gpu"]
    if gpu == "dedicada":
        return hw["gpu_tipo"] == "dedicada"
    if gpu == "integrada":
        return hw["n_gpus"] > 0
    return True


def sugerir_edicao(perfil, hw, regras):
    """Edicao sugerida para um perfil: (edicao, edicao_desktop, edicao_hardware, motivos)."""
    ed_hw, motivos = sugerir_edicao_hardware(hw, regras)
    pref = perfil["edicao_preferida"]
    if pref == "workstation" and workstation_atende(perfil, hw, regras):
        return "workstation", DESKTOP_WORKSTATION, ed_hw, motivos
    if pref == "escolar":
        return "escolar", ed_hw, ed_hw, motivos
    if pref == "lite" and regras["edicao"]["respeitar_preferencia_lite"]:
        return "lite", "lite", ed_hw, motivos
    return ed_hw, ed_hw, ed_hw, motivos


# ---------------------------------------------------------------- avisos

def _av(codigo, gravidade, mensagem):
    return {"codigo": codigo, "gravidade": gravidade, "mensagem": mensagem}


def avaliar_avisos(perfil_id, perfil, hw, regras, base, tenant, edicao, edicao_hw, modulos_sug):
    av = []
    mins = regras["minimos"]
    ram = hw["ram_nominal_gb"]
    nivel = hw["cpu_nivel"]
    if ram is None or nivel is None:
        av.append(_av("hardware_incompleto", "bloqueio", "RAM ou CPU nao foram lidas; refaca a sondagem"))
    else:
        if ram < mins["ram_nominal_gb"]:
            av.append(_av("ram_abaixo_do_minimo", "bloqueio", "RAM nominal %d GB abaixo do minimo da Estacao (%d GB)" % (ram, mins["ram_nominal_gb"])))
        elif ram < perfil["ram_min_gb"]:
            av.append(_av("ram_abaixo_do_perfil", "aviso", "RAM nominal %d GB abaixo do minimo do perfil %s (%d GB)" % (ram, perfil_id, perfil["ram_min_gb"])))
        if nivel < mins["cpu_nivel"]:
            av.append(_av("cpu_sem_64bits", "bloqueio", "CPU sem x86-64: a Estacao e so 64 bits"))
        else:
            if nivel < 2:
                av.append(_av("cpu_abaixo_v2", "aviso", "CPU x86-64-v%d, abaixo de v2" % nivel))
            exigido = regras["bases"][base]["cpu_nivel_min"]
            if nivel < exigido:
                av.append(_av("cpu_incompativel_com_base", "bloqueio", "a base %s exige x86-64-v%d e a CPU e v%d" % (base, exigido, nivel)))
    gpu = perfil["gpu"]
    if gpu != "nenhuma":
        if hw["n_gpus"] == 0:
            av.append(_av("gpu_ausente", "aviso", "o perfil pede GPU %s e nenhuma foi detectada" % gpu))
        elif gpu == "dedicada" and hw["gpu_tipo"] == "integrada":
            av.append(_av("gpu_dedicada_ausente", "aviso", "o perfil pede GPU dedicada e a detectada e integrada (%s)" % hw["gpu_classe"]))
        elif gpu == "dedicada" and hw["gpu_tipo"] == "desconhecida":
            av.append(_av("gpu_dedicada_a_confirmar", "aviso", "o perfil pede GPU dedicada e nao deu para saber se a detectada (%s) e dedicada ou integrada: a TI confirma" % hw["gpu_classe"]))
    if hw["gl_por_hardware"] is False:
        av.append(_av("sem_gl_por_hardware", "aviso", "sem aceleracao OpenGL por hardware (llvmpipe): desktop leve"))
    elif hw["gl_por_hardware"] is None and hw["n_gpus"] > 0:
        av.append(_av("gl_nao_testado", "info", "OpenGL por hardware nao foi testado; confirmar no primeiro boot"))
    if hw["disco_total_gb"] is not None and hw["disco_total_gb"] < mins["disco_gb"]:
        av.append(_av("disco_pequeno", "bloqueio", "disco de %s GB abaixo do minimo (%d GB)" % (hw["disco_total_gb"], mins["disco_gb"])))
    if hw["disco_tipo"] == "hdd":
        av.append(_av("disco_hdd", "info", "disco rotacional: boot e atualizacao mais lentos"))
    if hw["firmware"] == "BIOS":
        av.append(_av("bios_legado", "info", "firmware BIOS legado: sem Secure Boot"))
    if perfil["dados"] in ("sensivel", "sigiloso") and hw["tpm"] in ("ausente", "desconhecido"):
        av.append(_av("tpm_ausente_dados_sensiveis", "aviso", "perfil de dados %s sem TPM detectado: criptografia de disco sem selo de hardware" % perfil["dados"]))
    pref = perfil["edicao_preferida"]
    if pref == "comum" and edicao == "lite":
        av.append(_av("edicao_abaixo_da_preferida", "aviso", "o perfil prefere a edicao comum e o hardware leva a lite"))
    if pref == "workstation" and edicao != "workstation":
        av.append(_av("edicao_abaixo_da_preferida", "aviso", "o perfil prefere a edicao workstation e o hardware leva a %s" % edicao))
    min_ws = regras["edicao"]["workstation_ram_nominal_min_gb"]
    if (pref == "workstation" or edicao == "workstation") and ram is not None and ram < min_ws:
        av.append(_av("ram_abaixo_do_minimo_workstation", "aviso", "RAM nominal %d GB abaixo dos %d GB da edicao workstation" % (ram, min_ws)))
    if tenant.get("esfera") and tenant["esfera"] not in perfil["esferas"]:
        av.append(_av("perfil_fora_da_esfera", "bloqueio", "o perfil %s nao existe para a esfera %s" % (perfil_id, tenant["esfera"])))
    ep = tenant.get("endpoint_implantacao")
    if ep and not endpoint_confere(ep, tenant.get("dominio")):
        av.append(_av("endpoint_fora_do_dominio", "bloqueio", "o endpoint de implantacao precisa ser https dentro do dominio do tenant"))
    for m in modulos_sug:
        av.append(_av("modulo_detectado_nao_aplicado", "info", "periferico sugere o modulo %s; a TI confirma ou ignora" % m))
    av.sort(key=lambda a: (GRAVIDADES.index(a["gravidade"]), a["codigo"], a["mensagem"]))
    return av


# ---------------------------------------------------------------- manifesto

def decidir(sonda, catalogo, regras, perfil_id, tenant, via, descoberta="serie",
            modulos_extra=(), edicao_forcada=None, justificativa=None,
            operador=None, base=None, gerado_em=None, dhcp_opcao=None):
    if via not in VIAS:
        # "servidor" ou qualquer outra origem nao pode escolher o perfil
        raise ErroDecisao("via de resposta nao permitida: %r (so TI pela pergunta ou pre-cadastro)" % via, "via_nao_permitida")
    if descoberta not in DESCOBERTAS:
        raise ErroDecisao("descoberta desconhecida: %r" % descoberta, "descoberta_invalida")
    if dhcp_opcao is not None:
        if descoberta != "dhcp":
            raise ErroDecisao("opcao DHCP so vale com descoberta=dhcp", "dhcp_opcao_invalida")
        validar_dhcp_opcao(dhcp_opcao)
    base = base or regras["base_padrao"]
    if base not in regras["bases"]:
        raise ErroDecisao("base desconhecida: %r" % base, "base_desconhecida")
    perfil = catalogo.perfil(perfil_id)
    modulos_extra = sorted(set(modulos_extra))
    catalogo.exigir_modulos(modulos_extra)

    hw = hardware.resumir(sonda)
    edicao_sug, desktop, ed_hw, motivos = sugerir_edicao(perfil, hw, regras)
    edicao = edicao_sug
    forca = None
    if edicao_forcada and edicao_forcada != edicao_sug:
        if edicao_forcada not in EDICOES:
            raise ErroDecisao("edicao desconhecida: %r" % edicao_forcada, "edicao_invalida")
        if not (justificativa or "").strip():
            raise ErroDecisao("forcar a edicao exige justificativa", "justificativa_ausente")
        edicao = edicao_forcada
        desktop = ed_hw if edicao == "escolar" else (DESKTOP_WORKSTATION if edicao == "workstation" else edicao)
        forca = {"de": edicao_sug, "para": edicao, "justificativa": justificativa.strip()}

    sug = [m for m in hardware.modulos_detectados(hw, regras)
           if m not in perfil["modulos"] and m not in modulos_extra]
    avisos = avaliar_avisos(perfil_id, perfil, hw, regras, base, tenant, edicao, ed_hw, sug)
    if forca and forca["para"] == "comum" and ed_hw == "lite":
        avisos.append(_av("edicao_forcada_acima_do_hardware", "aviso", "edicao comum forcada em hardware que sugere lite: " + ",".join(motivos)))
        avisos.sort(key=lambda a: (GRAVIDADES.index(a["gravidade"]), a["codigo"], a["mensagem"]))

    configuracao = {
        "edicao": edicao,
        "edicao_desktop": desktop,
        "edicao_sugerida_hardware": ed_hw,
        "motivos_edicao_hardware": motivos,
        "base": base,
        "motor": regras["bases"][base]["motor"],
        "imagem": {"ref": regras["imagem_modelo"].format(base=base, edicao_desktop=("workstation" if edicao == "workstation" else desktop))},
        "perfil": {
            "id": perfil_id,
            "familia": perfil["familia"],
            "ram_min_gb": perfil["ram_min_gb"],
            "gpu": perfil["gpu"],
            "sessao": perfil["sessao"],
            "dados": perfil["dados"],
            "rede": perfil["rede"],
            "modulos": list(perfil["modulos"]),
            "apps": list(perfil["apps"]),
        },
        "modulos": sorted(set(perfil["modulos"]) | set(modulos_extra)),
        "modulos_sugeridos": sug,
        "disco": {"alvo": "auto", **regras["disco"], "apagar": True},
        "tenant": {k: tenant.get(k) for k in ("orgao", "ibge", "endpoint_implantacao", "canal", "nucleo_versao")},
        "politica": {"edicao": edicao, "desktop": desktop},
        "catalogo_sha256": catalogo.sha256,
        "hardware": {k: hw[k] for k in ("ram_nominal_gb", "cpu_nivel", "gpu_classe", "gpu_tipo", "gl_por_hardware",
                                         "disco_tipo", "disco_total_gb", "firmware", "tpm", "secure_boot")},
        "avisos": avisos,
    }
    return {
        "esquema": ESQUEMA,
        "configuracao": configuracao,
        "hash_configuracao": hash_configuracao(configuracao),
        "origem": {
            "via": via,
            "descoberta": descoberta,
            "operador": operador or ("ti-pin" if via == "pergunta" else "precadastro"),
            "id_maquina": hw["id_maquina"],
            "gerado_em": gerado_em or agora_utc(),
            "edicao_forcada": forca,
            **({"dhcp_opcao": dhcp_opcao} if dhcp_opcao is not None else {}),
        },
        "assinatura": assinatura_prevista(),
    }


def assinatura_prevista():
    """So descreve. O manifesto sai sem assinatura; o pipeline do tenant assina (ver README)."""
    return {
        "estado": "nao-assinado",
        "prevista": {
            "algoritmo": "minisign (Ed25519)",
            "escopo": "bytes canonicos de `configuracao` (JSON com chaves ordenadas, sem espacos) e hash_configuracao",
            "chave": "publica do tenant (ou da Beta), fixada no nucleo.lock do tenant; nunca na midia",
            "verificador": "o motor recusa manifesto com assinatura invalida antes de tocar no disco",
        },
        "valor": None,
    }


def bloqueios(manifesto):
    return [a for a in manifesto["configuracao"]["avisos"] if a["gravidade"] == "bloqueio"]
