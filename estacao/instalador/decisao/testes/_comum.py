import json
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI))

from beta_decisao.catalogo import Catalogo, CATALOGO_PADRAO  # noqa: E402
from beta_decisao.cli import carregar_regras  # noqa: E402
from beta_decisao.decidir import decidir  # noqa: E402
import sinteticos as S  # noqa: E402

RAIZ = S.RAIZ
TENANT_EXEMPLO = RAIZ / "config" / "tenants" / "exemplo-betim"
DATA = "2026-01-15T12:00:00Z"
ENDPOINT = "https://implantacao.betim-exemplo.mg.gov.br"

CAT = Catalogo()
REGRAS = carregar_regras()
TENANT = {"orgao": "prefeitura-betim-exemplo", "ibge": "3106705", "esfera": "municipal",
          "dominio": "betim-exemplo.mg.gov.br", "canal": "piloto", "nucleo_versao": "1.0.0",
          "endpoint_implantacao": ENDPOINT}


def planejar(sonda, perfil, via="precadastro", tenant=None, base="debian", **kw):
    """Atalho: base debian por padrao para nao bloquear CPU v1 nos casos de hardware antigo."""
    return decidir(sonda, CAT, REGRAS, perfil, tenant or TENANT, via, base=base, gerado_em=DATA, **kw)


def codigos(m, gravidade=None):
    return {a["codigo"] for a in m["configuracao"]["avisos"] if gravidade in (None, a["gravidade"])}
