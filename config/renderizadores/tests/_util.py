"""Apoio dos testes dos renderizadores."""
import importlib.util
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parents[1]
CONFIG = AQUI.parent
NUCLEO = CONFIG / "nucleo"
EXEMPLO = CONFIG / "tenants" / "exemplo-betim"
for p in (str(CONFIG / "ferramentas"), str(AQUI)):
    if p not in sys.path:
        sys.path.insert(0, p)

_spec = importlib.util.spec_from_file_location("util_ferramentas", CONFIG / "ferramentas" / "tests" / "_util.py")
_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_mod)
TenantTemporario = _mod.TenantTemporario

import compor  # noqa: E402
import renderizar  # noqa: E402
import validar  # noqa: E402


def compor_exemplo(dir_tenant=EXEMPLO):
    rel, comp = validar.validar_tenant(dir_tenant, NUCLEO)
    assert rel.ok, rel.erros
    return comp


def renderizar_exemplo(comp=None, **kw):
    arquivos, avisos = renderizar.renderizar_tudo(comp or compor_exemplo(), tema_id="b" * 32, **kw)
    return arquivos
