"""Edicao Workstation: o motor a escolhe quando o perfil a prefere e o hardware atende (16 GB e a GPU exigida);
senao cai para a Comum com aviso. Perfis: engenharia-cad (GPU dedicada) e desenvolvimento (GPU integrada)."""
import unittest

import sinteticos as S
from _comum import CAT, REGRAS, TENANT, DATA, codigos, planejar
from beta_decisao import validar
from beta_decisao.decidir import decidir, hash_configuracao

GPU_DESCONHECIDA = {"fabricante": "Fabricante X", "modelo": "Placa Y", "driver": "x", "driver_versao": None}
RAM_16 = 15800  # medido; 16 GB nominais


def conf(m):
    return m["configuracao"]


class TestWorkstationEscolhida(unittest.TestCase):
    def test_perfis_que_preferem_workstation_vem_do_catalogo(self):
        pref = {p for p, v in CAT.perfis.items() if v["edicao_preferida"] == "workstation"}
        self.assertTrue({"engenharia-cad", "desenvolvimento"} <= pref)

    def test_cad_com_16gb_e_gpu_dedicada(self):
        m = planejar(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad")
        c = conf(m)
        self.assertEqual((c["edicao"], c["edicao_desktop"]), ("workstation", "comum"))
        self.assertEqual(c["politica"], {"edicao": "workstation", "desktop": "comum"})
        self.assertTrue(c["imagem"]["ref"].endswith(":workstation"))  # imagem propria (Containerfile.workstation), desktop da Comum
        self.assertEqual(codigos(m, "aviso") | codigos(m, "bloqueio"), set())
        validar.exigir_valido(m, CAT)

    def test_desenvolvimento_com_16gb_e_gpu_integrada(self):
        m = planejar(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(S.GPU_INTEL,)), "desenvolvimento")
        self.assertEqual(conf(m)["edicao"], "workstation")
        self.assertEqual(codigos(m, "aviso") | codigos(m, "bloqueio"), set())
        validar.exigir_valido(m, CAT)

    def test_limite_de_ram_vem_das_regras(self):
        # 3 GB abaixo dos 16 nominais nao basta; 32 GB e mais que suficiente
        self.assertEqual(conf(planejar(S.maquina(ram_mb=31000, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad"))["edicao"], "workstation")
        regras = {**REGRAS, "edicao": {**REGRAS["edicao"], "workstation_ram_nominal_min_gb": 8}}
        m = decidir(S.maquina(ram_mb=7800, nivel=3, gpus=(S.GPU_NVIDIA,)), CAT, regras, "engenharia-cad", TENANT, "precadastro", base="debian", gerado_em=DATA)
        self.assertEqual(conf(m)["edicao"], "workstation")


class TestWorkstationNaoAtende(unittest.TestCase):
    def comum_com_aviso(self, sonda, perfil, *esperados):
        m = planejar(sonda, perfil)
        c = conf(m)
        self.assertEqual((c["edicao"], c["edicao_desktop"]), ("comum", "comum"))
        self.assertEqual(c["politica"], {"edicao": "comum", "desktop": "comum"})
        for cod in ("edicao_abaixo_da_preferida",) + esperados:
            self.assertIn(cod, codigos(m, "aviso"))
        self.assertEqual(codigos(m, "bloqueio"), set())
        validar.exigir_valido(m, CAT)
        return m

    def test_cad_com_8gb(self):
        self.comum_com_aviso(S.maquina(ram_mb=7800, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad",
                             "ram_abaixo_do_minimo_workstation", "ram_abaixo_do_perfil")

    def test_desenvolvimento_com_8gb(self):
        self.comum_com_aviso(S.maquina(ram_mb=7800, nivel=3, gpus=(S.GPU_INTEL,)), "desenvolvimento", "ram_abaixo_do_minimo_workstation")

    def test_cad_com_16gb_e_gpu_integrada(self):
        m = self.comum_com_aviso(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(S.GPU_INTEL,)), "engenharia-cad", "gpu_dedicada_ausente")
        self.assertNotIn("ram_abaixo_do_minimo_workstation", codigos(m))

    def test_cad_com_16gb_e_gpu_a_confirmar(self):
        m = self.comum_com_aviso(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(GPU_DESCONHECIDA,)), "engenharia-cad", "gpu_dedicada_a_confirmar")
        self.assertNotIn("ram_abaixo_do_minimo_workstation", codigos(m))

    def test_cad_com_16gb_sem_gpu(self):
        self.comum_com_aviso(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(), gl=True), "engenharia-cad", "gpu_ausente")

    def test_desenvolvimento_com_16gb_sem_gpu(self):
        # o perfil exige GPU integrada; sem nenhuma GPU detectada, nao e Workstation
        m = planejar(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(), gl=True), "desenvolvimento")
        self.assertEqual(conf(m)["edicao"], "comum")
        self.assertIn("gpu_ausente", codigos(m, "aviso"))

    def test_hardware_que_leva_a_lite_nao_e_workstation(self):
        m = planejar(S.maquina(ram_mb=RAM_16, nivel=1, gpus=(S.GPU_NVIDIA,)), "engenharia-cad")
        self.assertEqual(conf(m)["edicao"], "lite")
        self.assertIn("edicao_abaixo_da_preferida", codigos(m, "aviso"))

    def test_perfil_que_nao_prefere_workstation_nunca_a_recebe(self):
        for pid, p in CAT.perfis.items():
            if p["edicao_preferida"] != "workstation":
                with self.subTest(pid):
                    m = planejar(S.maquina(ram_mb=31000, nivel=3, gpus=(S.GPU_NVIDIA,)), pid)
                    self.assertNotEqual(conf(m)["edicao"], "workstation")


class TestWorkstationForcada(unittest.TestCase):
    def test_forcar_exige_justificativa_e_usa_desktop_comum(self):
        sonda = S.maquina(ram_mb=7800, nivel=3, gpus=(S.GPU_NVIDIA,))
        from beta_decisao.erros import ErroDecisao
        with self.assertRaises(ErroDecisao):
            planejar(sonda, "administrativo", edicao_forcada="workstation")
        m = planejar(sonda, "administrativo", edicao_forcada="workstation", justificativa="maquina do setor de projetos")
        self.assertEqual((conf(m)["edicao"], conf(m)["edicao_desktop"]), ("workstation", "comum"))
        self.assertIn("ram_abaixo_do_minimo_workstation", codigos(m, "aviso"))
        self.assertEqual(m["origem"]["edicao_forcada"]["para"], "workstation")
        validar.exigir_valido(m, CAT)

    def test_validador_recusa_workstation_com_desktop_lite(self):
        m = planejar(S.maquina(ram_mb=RAM_16, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad")
        m["configuracao"]["edicao_desktop"] = "lite"
        m["configuracao"]["politica"]["desktop"] = "lite"
        self.assertTrue(any("workstation" in e for e in validar.validar_manifesto(m, CAT)))


if __name__ == "__main__":
    unittest.main()


class TestModuloOpcionalVscodium(unittest.TestCase):
    """O VSCodium e modulo opcional (estacao/vscodium-modulo-opcional): a TI liga por maquina ou por tenant."""

    def maquina(self):
        return S.maquina(ram_mb=RAM_16, nivel=3, gpus=(S.GPU_INTEL,))

    def test_esta_no_catalogo_como_opcional_e_fora_de_todo_perfil(self):
        self.assertIn("vscodium", CAT.modulos)
        self.assertEqual(CAT.opcionais(), ["vscodium"])
        self.assertTrue(CAT.modulos["vscodium"]["opcional"])
        usam = [p for p, v in CAT.perfis.items() if "vscodium" in v["modulos"]]
        self.assertEqual(usam, [])

    def test_desenvolvimento_sem_extra_nao_traz_o_vscodium(self):
        m = planejar(self.maquina(), "desenvolvimento")
        self.assertNotIn("vscodium", conf(m)["modulos"])

    def test_modulos_extra_aceita_no_perfil_desenvolvimento(self):
        base = planejar(self.maquina(), "desenvolvimento")
        m = planejar(self.maquina(), "desenvolvimento", modulos_extra=["vscodium"])
        c = conf(m)
        self.assertEqual(c["edicao"], "workstation")
        self.assertIn("vscodium", c["modulos"])
        self.assertNotIn("vscodium", c["perfil"]["modulos"])
        self.assertEqual(c["modulos"], sorted(conf(base)["modulos"] + ["vscodium"]))
        self.assertNotEqual(m["hash_configuracao"], base["hash_configuracao"])
        self.assertEqual(codigos(m, "aviso") | codigos(m, "bloqueio"), set())
        validar.exigir_valido(m, CAT)

    def test_modulos_extra_aceita_em_outro_perfil(self):
        m = planejar(S.maquina(), "administrativo", modulos_extra=["vscodium"])
        self.assertIn("vscodium", conf(m)["modulos"])
        validar.exigir_valido(m, CAT)

    def test_validador_recusa_modulo_opcional_como_padrao_do_perfil(self):
        m = planejar(self.maquina(), "desenvolvimento", modulos_extra=["vscodium"])
        c = conf(m)
        c["perfil"]["modulos"] = sorted(c["perfil"]["modulos"] + ["vscodium"])
        m["hash_configuracao"] = hash_configuracao(c)
        erros = validar.validar_manifesto(m, CAT)
        self.assertTrue(any("opcional" in e for e in erros), erros)
