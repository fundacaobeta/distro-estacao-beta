"""Autenticacao da TI por PIN/senha. Quem responde e a TI ou o pre-cadastro, nunca o servidor publico.

O repositorio NAO guarda PIN nem senha. So o derivado (PBKDF2-HMAC-SHA256 com sal) e lido de
configuracao fora do repositorio: variavel BETA_TI_PIN_HASH (o texto) ou BETA_TI_PIN_ARQ (um
arquivo com o texto). Gere o derivado com `beta_plan.py gerar-pin-hash`.
Formato: pbkdf2-sha256$<iteracoes>$<sal-hex>$<hash-hex>
"""
import hashlib
import hmac
import os
import secrets

from .erros import ErroAutenticacao, ErroDecisao

ITERACOES_PADRAO = 600_000
TAMANHO_MIN_PIN = 6


def gerar_hash_pin(pin, iteracoes=ITERACOES_PADRAO):
    if len(pin) < TAMANHO_MIN_PIN:
        raise ErroDecisao("PIN curto demais (minimo %d caracteres)" % TAMANHO_MIN_PIN, "pin_fraco")
    sal = secrets.token_bytes(16)
    h = hashlib.pbkdf2_hmac("sha256", pin.encode("utf-8"), sal, iteracoes)
    return "pbkdf2-sha256$%d$%s$%s" % (iteracoes, sal.hex(), h.hex())


def verificar_pin(pin, derivado):
    try:
        alg, it, sal, esperado = derivado.strip().split("$")
        if alg != "pbkdf2-sha256":
            return False
        h = hashlib.pbkdf2_hmac("sha256", pin.encode("utf-8"), bytes.fromhex(sal), int(it))
        return hmac.compare_digest(h.hex(), esperado)
    except (ValueError, AttributeError):
        return False


def derivado_configurado(ambiente=None):
    amb = os.environ if ambiente is None else ambiente
    if amb.get("BETA_TI_PIN_HASH"):
        return amb["BETA_TI_PIN_HASH"].strip()
    arq = amb.get("BETA_TI_PIN_ARQ")
    if arq:
        with open(arq, encoding="utf-8") as f:
            return f.read().strip()
    raise ErroAutenticacao("PIN da TI nao configurado (BETA_TI_PIN_HASH ou BETA_TI_PIN_ARQ)", "ti_nao_configurada")


def autenticar(ler_pin, derivado, tentativas=3):
    """ler_pin() devolve o PIN digitado. Falha fechada depois de `tentativas` erros."""
    for _ in range(tentativas):
        if verificar_pin(ler_pin(), derivado):
            return True
    raise ErroAutenticacao("PIN da TI incorreto", "pin_incorreto")
