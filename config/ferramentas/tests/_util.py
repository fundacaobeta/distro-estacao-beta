"""Apoio dos testes: caminhos e copia editavel do tenant de exemplo."""
import shutil
import sys
import tempfile
from pathlib import Path

FERRAMENTAS = Path(__file__).resolve().parents[1]
CONFIG = FERRAMENTAS.parent
NUCLEO = CONFIG / "nucleo"
EXEMPLO = CONFIG / "tenants" / "exemplo-betim"
if str(FERRAMENTAS) not in sys.path:
    sys.path.insert(0, str(FERRAMENTAS))

import yaml  # noqa: E402


class TenantTemporario:
    """Copia do tenant de exemplo em pasta temporaria, com atalhos para editar YAML."""

    def __init__(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.raiz = Path(self._tmp.name) / "tenant"
        shutil.copytree(EXEMPLO, self.raiz)

    def limpar(self):
        self._tmp.cleanup()

    def ler(self, rel):
        return yaml.safe_load((self.raiz / rel).read_text(encoding="utf-8"))

    def escrever(self, rel, dados):
        arq = self.raiz / rel
        arq.parent.mkdir(parents=True, exist_ok=True)
        arq.write_text(yaml.safe_dump(dados, allow_unicode=True, sort_keys=False), encoding="utf-8")

    def editar(self, rel, funcao):
        d = self.ler(rel)
        funcao(d)
        self.escrever(rel, d)
