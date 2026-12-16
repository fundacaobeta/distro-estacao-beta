"""Verificacao de assinaturas minisign em Python puro (so biblioteca padrao).

Existe para o agente de pull de referencia nao depender de nenhum binario alem do Python.
So VERIFICA (dados publicos), por isso nao precisa ser constante no tempo. A assinatura
continua sendo feita pelo binario `minisign`. O agente definitivo (Rust) usa a crate
`minisign-verify`; veja ESTUDO.md.

Formato (https://jedisct1.github.io/minisign/#signature-format):
  chave publica: "untrusted comment: ..." / base64("Ed" + keyid[8] + pk[32])
  assinatura:    "untrusted comment: ..." / base64(alg[2] + keyid[8] + sig[64]) /
                 "trusted comment: ..."   / base64(sig_global[64])
  alg "ED" = Ed25519 sobre BLAKE2b-512(arquivo) (padrao); "Ed" = legado, sobre o arquivo.
  sig_global = Ed25519(sig[64] + trusted_comment) e protege o comentario confiavel.
Ed25519 conforme RFC 8032 (verificacao estrita: s < L, pontos validos).
"""
from __future__ import annotations

import base64
import binascii
import hashlib
from dataclasses import dataclass


class ErroAssinatura(Exception):
    pass


# ----------------------------------------------------------------- Ed25519 (RFC 8032)
_P = 2**255 - 19
_L = 2**252 + 27742317777372353535851937790883648493
_D = -121665 * pow(121666, _P - 2, _P) % _P
_I = pow(2, (_P - 1) // 4, _P)
_GY = 4 * pow(5, _P - 2, _P) % _P


def _recuperar_x(y: int, sinal: int):
    if y >= _P:
        return None
    x2 = (y * y - 1) * pow(_D * y * y + 1, _P - 2, _P) % _P
    if x2 == 0:
        return None if sinal else 0
    x = pow(x2, (_P + 3) // 8, _P)
    if (x * x - x2) % _P != 0:
        x = x * _I % _P
    if (x * x - x2) % _P != 0:
        return None
    if (x & 1) != sinal:
        x = _P - x
    return x


_GX = _recuperar_x(_GY, 0)
_G = (_GX, _GY, 1, _GX * _GY % _P)
_ZERO = (0, 1, 1, 0)


def _soma(a, b):
    A = (a[1] - a[0]) * (b[1] - b[0]) % _P
    B = (a[1] + a[0]) * (b[1] + b[0]) % _P
    C = 2 * a[3] * b[3] * _D % _P
    D = 2 * a[2] * b[2] % _P
    E, F, G, H = B - A, D - C, D + C, B + A
    return (E * F % _P, G * H % _P, F * G % _P, E * H % _P)


def _mult(s: int, ponto):
    q = _ZERO
    while s > 0:
        if s & 1:
            q = _soma(q, ponto)
        ponto = _soma(ponto, ponto)
        s >>= 1
    return q


def _igual(a, b) -> bool:
    return (a[0] * b[2] - b[0] * a[2]) % _P == 0 and (a[1] * b[2] - b[1] * a[2]) % _P == 0


def _decodificar(s: bytes):
    if len(s) != 32:
        return None
    y = int.from_bytes(s, "little")
    sinal = y >> 255
    y &= (1 << 255) - 1
    x = _recuperar_x(y, sinal)
    if x is None:
        return None
    return (x, y, 1, x * y % _P)


def ed25519_verificar(pk: bytes, mensagem: bytes, sig: bytes) -> bool:
    if len(pk) != 32 or len(sig) != 64:
        return False
    A = _decodificar(pk)
    R = _decodificar(sig[:32])
    s = int.from_bytes(sig[32:], "little")
    if A is None or R is None or s >= _L:
        return False
    h = int.from_bytes(hashlib.sha512(sig[:32] + pk + mensagem).digest(), "little") % _L
    return _igual(_mult(s, _G), _soma(R, _mult(h, A)))


# ----------------------------------------------------------------- formato minisign
@dataclass(frozen=True)
class ChavePublica:
    id_chave: bytes   # 8 bytes
    pk: bytes         # 32 bytes

    @property
    def id_hex(self) -> str:
        return self.id_chave[::-1].hex().upper()  # como o minisign imprime (ex.: 010D955A3BBB19F9)

    def texto(self) -> str:
        """Linha base64 da chave publica (a usada em `minisign -P`)."""
        return base64.b64encode(b"Ed" + self.id_chave + self.pk).decode()


def _b64(linha: str, tamanho: int, o_que: str) -> bytes:
    try:
        bruto = base64.b64decode(linha.strip(), validate=True)
    except (binascii.Error, ValueError) as e:
        raise ErroAssinatura(f"{o_que}: base64 invalido") from e
    if len(bruto) != tamanho:
        raise ErroAssinatura(f"{o_que}: tamanho {len(bruto)}, esperado {tamanho}")
    return bruto


def ler_chave_publica(texto: str) -> ChavePublica:
    """Aceita o arquivo .pub inteiro ou so a linha base64."""
    linhas = [l for l in texto.strip().splitlines() if l.strip() and not l.startswith("untrusted comment:")]
    if len(linhas) != 1:
        raise ErroAssinatura("chave publica minisign: esperada uma linha base64")
    bruto = _b64(linhas[0], 42, "chave publica")
    if bruto[:2] != b"Ed":
        raise ErroAssinatura("chave publica minisign: algoritmo nao suportado (so Ed25519)")
    return ChavePublica(bruto[2:10], bruto[10:])


@dataclass(frozen=True)
class Assinatura:
    alg: bytes
    id_chave: bytes
    sig: bytes
    comentario_confiavel: str
    sig_global: bytes


def ler_assinatura(texto: str) -> Assinatura:
    linhas = texto.rstrip("\n").split("\n")
    if len(linhas) != 4 or not linhas[0].startswith("untrusted comment:") or not linhas[2].startswith("trusted comment:"):
        raise ErroAssinatura("arquivo de assinatura minisign malformado")
    bruto = _b64(linhas[1], 74, "assinatura")
    return Assinatura(bruto[:2], bruto[2:10], bruto[10:], linhas[2][len("trusted comment: "):],
                      _b64(linhas[3], 64, "assinatura global"))


def verificar(dados: bytes, texto_assinatura: str, chave: ChavePublica, aceitar_legado: bool = False) -> str:
    """Confere a assinatura de `dados`. Devolve o comentario confiavel ou levanta ErroAssinatura."""
    a = ler_assinatura(texto_assinatura)
    if a.id_chave != chave.id_chave:
        raise ErroAssinatura("a assinatura foi feita por outra chave (id diferente)")
    if a.alg == b"ED":
        mensagem = hashlib.blake2b(dados, digest_size=64).digest()
    elif a.alg == b"Ed":
        if not aceitar_legado:
            raise ErroAssinatura("assinatura no formato legado (sem prehash) recusada")
        mensagem = dados
    else:
        raise ErroAssinatura("algoritmo de assinatura desconhecido")
    if not ed25519_verificar(chave.pk, mensagem, a.sig):
        raise ErroAssinatura("assinatura invalida")
    if not ed25519_verificar(chave.pk, a.sig + a.comentario_confiavel.encode("utf-8"), a.sig_global):
        raise ErroAssinatura("assinatura do comentario confiavel invalida")
    return a.comentario_confiavel


def comentario_para_dict(comentario: str) -> dict[str, str]:
    """`beta.pacote/v1 tenant=x hash=y` -> {'_tipo': 'beta.pacote/v1', 'tenant': 'x', 'hash': 'y'}."""
    partes = comentario.split()
    saida = {"_tipo": partes[0]} if partes else {}
    for p in partes[1:]:
        if "=" in p:
            k, v = p.split("=", 1)
            saida[k] = v
    return saida
