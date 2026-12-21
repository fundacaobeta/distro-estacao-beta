"""Leitura (somente leitura) do catalogo de perfis do nucleo: config/nucleo/perfis.yaml."""
import hashlib
from pathlib import Path

import yaml

from .erros import ErroDecisao

RAIZ = Path(__file__).resolve().parents[4]
CATALOGO_PADRAO = RAIZ / "config" / "nucleo" / "perfis.yaml"
EDICOES = ("lite", "comum", "escolar", "workstation")
# Desktop e imagem de cada edicao que nao tem imagem propria: a Workstation usa a imagem da Comum.
DESKTOP_WORKSTATION = "comum"


class Catalogo:
    def __init__(self, caminho=None):
        self.caminho = Path(caminho) if caminho else CATALOGO_PADRAO
        dados = self.caminho.read_bytes()
        self.sha256 = hashlib.sha256(dados).hexdigest()
        doc = yaml.safe_load(dados)
        self.modulos = doc["modulos"]
        self.perfis = doc["perfis"]

    def perfil(self, perfil_id):
        if perfil_id not in self.perfis:
            raise ErroDecisao("perfil desconhecido no catalogo: %r" % perfil_id, "perfil_desconhecido")
        return self.perfis[perfil_id]

    def familias(self, esfera=None):
        """Famílias na ordem do catálogo, só com perfis da esfera (se dada)."""
        achadas = []
        for pid in self.ids(esfera):
            fam = self.perfis[pid]["familia"]
            if fam not in achadas:
                achadas.append(fam)
        return achadas

    def ids(self, esfera=None, familia=None):
        return [
            pid for pid, p in self.perfis.items()
            if (esfera is None or esfera in p["esferas"])
            and (familia is None or p["familia"] == familia)
        ]

    def opcionais(self):
        """Modulos que so entram por modulos_extra (TI): nenhum perfil os traz por padrao."""
        return sorted(m for m, d in self.modulos.items() if (d or {}).get("opcional"))

    def exigir_modulos(self, modulos):
        for m in modulos:
            if m not in self.modulos:
                raise ErroDecisao("modulo desconhecido no catalogo: %r" % m, "modulo_desconhecido")
