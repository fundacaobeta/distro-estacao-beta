"""Testes do catálogo de perfis e módulos do núcleo."""
import copy
import subprocess
import sys
import unittest
from pathlib import Path

import yaml

FERR = Path(__file__).resolve().parent.parent
NUCLEO = FERR.parent / "nucleo"
sys.path.insert(0, str(FERR))

import compor  # noqa: E402


class TestCatalogoPerfis(unittest.TestCase):
    def setUp(self):
        self.cat = yaml.safe_load((NUCLEO / "perfis.yaml").read_text(encoding="utf-8"))

    def test_seis_perfis_originais_continuam(self):
        for s in ("administrativo", "portaria", "arte", "escola", "saude", "quiosque"):
            self.assertIn(s, self.cat["perfis"])

    def test_modulos_referenciados_existem(self):
        mods = set(self.cat["modulos"])
        for slug, p in self.cat["perfis"].items():
            for m in p.get("modulos", []):
                self.assertIn(m, mods, f"{slug} usa modulo inexistente {m}")

    def test_vscodium_e_modulo_opcional_fora_de_todo_perfil(self):
        """estacao/vscodium-modulo-opcional: a TI liga por modulos_extra; nenhum perfil o traz por padrao."""
        self.assertTrue(self.cat["modulos"]["vscodium"].get("opcional"))
        for slug, p in self.cat["perfis"].items():
            for m, d in self.cat["modulos"].items():
                if d.get("opcional"):
                    self.assertNotIn(m, p.get("modulos", []), f"{slug} traz o modulo opcional {m}")

    def test_validador_recusa_perfil_com_modulo_opcional(self):
        import validar
        doc = copy.deepcopy(self.cat)
        doc["perfis"]["desenvolvimento"]["modulos"].append("vscodium")
        erros = validar.regras_entre_campos(doc)
        self.assertTrue(any("opcional" in e for e in erros), erros)

    def test_lite_respeita_hardware(self):
        for slug, p in self.cat["perfis"].items():
            if p.get("edicao_preferida") == "lite":
                self.assertLessEqual(p.get("ram_min_gb", 2), 4, slug)
                self.assertNotEqual(p.get("gpu"), "dedicada", slug)

    def test_workstation_so_para_quem_pede_16gb_e_gpu(self):
        """A edicao Workstation (estacao/edicao-workstation) e dos perfis de 16 GB com GPU; os quatro a preferem."""
        quatro = {"engenharia-cad", "geoprocessamento", "audiovisual", "desenvolvimento"}
        preferem = {slug for slug, p in self.cat["perfis"].items() if p.get("edicao_preferida") == "workstation"}
        self.assertEqual(preferem, quatro)
        for slug in preferem:
            p = self.cat["perfis"][slug]
            self.assertGreaterEqual(p["ram_min_gb"], 16, slug)
            self.assertIn(p["gpu"], ("integrada", "dedicada"), slug)

    def test_esquema_e_padroes_aceitam_workstation(self):
        esquema = yaml.safe_load((FERR.parent / "esquema" / "tenant.v1.schema.yaml").read_text(encoding="utf-8"))
        permitidas = esquema["properties"]["edicoes"]["properties"]["permitidas"]["items"]["enum"]
        self.assertIn("workstation", permitidas)
        padroes = yaml.safe_load((NUCLEO / "padroes.yaml").read_text(encoding="utf-8"))
        self.assertIn("workstation", padroes["edicoes"]["permitidas"])

    def test_dados_sensiveis_tem_modulo_ou_rede_restrita(self):
        for slug, p in self.cat["perfis"].items():
            if p.get("dados") == "sigiloso":
                self.assertIn(p.get("rede"), ("restrita", "isolada", "padrao"), slug)

    def test_cobre_as_tres_esferas(self):
        esferas = {e for p in self.cat["perfis"].values() for e in p.get("esferas", [])}
        self.assertEqual(esferas, {"municipal", "estadual", "federal"})

    def test_nucleo_carrega_perfis_e_modulos(self):
        camada, _ = compor.carregar_nucleo(NUCLEO)
        self.assertIn("engenharia-cad", camada["perfis"])
        self.assertIn("token-icp", camada["modulos"])

    def test_perfis_em_dois_lugares_e_erro(self):
        import tempfile, shutil
        with tempfile.TemporaryDirectory() as d:
            dd = Path(d) / "nucleo"
            shutil.copytree(NUCLEO, dd)
            pad = yaml.safe_load((dd / "padroes.yaml").read_text(encoding="utf-8"))
            pad["perfis"] = {"x": {"descricao": "y"}}
            (dd / "padroes.yaml").write_text(yaml.safe_dump(pad), encoding="utf-8")
            with self.assertRaises(compor.ErroComposicao):
                compor.carregar_nucleo(dd)

    def test_doc_perfis_atualizada(self):
        r = subprocess.run([sys.executable, str(FERR / "gerar_doc_perfis.py"), "--checar"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)


if __name__ == "__main__":
    unittest.main()
