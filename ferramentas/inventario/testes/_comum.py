"""Utilidades dos testes: caminhos relativos ao repositorio e dataset sintetico em cache."""
import os
import sys
import tempfile

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
if RAIZ not in sys.path:
    sys.path.insert(0, RAIZ)
if AQUI not in sys.path:
    sys.path.insert(0, AQUI)

import gerar_sinteticos  # noqa: E402

_cache = {}


def dataset(n=7000, semente=20261215, perfil="misto"):
    """Gera (uma vez por processo) o diretorio com n inventarios sinteticos.
    Devolve (diretorio, lista de maquinas em memoria com _ano_compra)."""
    chave = (n, semente, perfil)
    if chave not in _cache:
        d = tempfile.mkdtemp(prefix="beta-inv-teste-")
        ms = gerar_sinteticos.gerar(n, semente, perfil)
        gerar_sinteticos.gravar(ms, d)
        _cache[chave] = (d, ms)
    return _cache[chave]
