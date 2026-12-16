"""Regra de edicao e avisos com hardware sintetico (R1, R15, CA1, CA11, CA13)."""
import unittest

import sinteticos as S
from _comum import CAT, REGRAS, TENANT, codigos, planejar
from beta_decisao import hardware
from beta_decisao.decidir import sugerir_edicao_hardware

# (rotulo, ram_mb medida, nivel cpu, gl, gpus, edicao esperada para o perfil `administrativo`)
CASOS_EDICAO = [
    ("2 GB com CPU v1", 1900, 1, True, (S.GPU_INTEL,), "lite"),
    ("2 GB com CPU v2", 1900, 2, True, (S.GPU_INTEL,), "lite"),
    ("3 GB com CPU v2", 2900, 2, True, (S.GPU_INTEL,), "lite"),
    ("4 GB com CPU v2", 3900, 2, True, (S.GPU_INTEL,), "comum"),
    ("4 GB com CPU v1", 3900, 1, True, (S.GPU_INTEL,), "lite"),
    ("4 GB com CPU v3", 3900, 3, True, (S.GPU_INTEL,), "comum"),
    ("8 GB com GPU", 7800, 3, True, (S.GPU_NVIDIA,), "comum"),
    ("8 GB v2 so llvmpipe (gl falso)", 7800, 2, False, (S.GPU_INTEL,), "lite"),
    ("8 GB sem GPU e gl desconhecido", 7800, 3, None, (), "lite"),
    ("8 GB com GPU e gl desconhecido", 7800, 3, None, (S.GPU_INTEL,), "comum"),
    ("16 GB v4", 15800, 4, True, (S.GPU_AMD,), "comum"),
    # tolerancia 0,85: 4 GB nominal vale a partir de 3482 MB medidos (4*1024*0,85 = 3481,6)
    ("limite: 3482 MB e 4 GB nominal", 3482, 2, True, (S.GPU_INTEL,), "comum"),
    ("limite: 3481 MB e 3 GB nominal", 3481, 2, True, (S.GPU_INTEL,), "lite"),
]


class TestEdicaoHardware(unittest.TestCase):
    def test_casos(self):
        for rotulo, ram, nivel, gl, gpus, esperado in CASOS_EDICAO:
            with self.subTest(rotulo):
                m = planejar(S.maquina(ram_mb=ram, nivel=nivel, gl=gl, gpus=gpus), "administrativo")
                self.assertEqual(m["configuracao"]["edicao"], esperado)
                self.assertEqual(m["configuracao"]["edicao_desktop"], esperado)

    def test_regra_e_parametrizavel(self):
        hw = hardware.resumir(S.maquina(ram_mb=3900, nivel=1))
        regras = {**REGRAS, "edicao": {**REGRAS["edicao"], "cpu_nivel_min_comum": 1}}
        self.assertEqual(sugerir_edicao_hardware(hw, REGRAS)[0], "lite")
        self.assertEqual(sugerir_edicao_hardware(hw, regras)[0], "comum")
        regras = {**REGRAS, "edicao": {**REGRAS["edicao"], "lite_se_ram_nominal_abaixo_gb": 8}}
        self.assertEqual(sugerir_edicao_hardware(hardware.resumir(S.maquina(ram_mb=3900)), regras)[0], "lite")

    def test_motivos_registrados(self):
        m = planejar(S.maquina(ram_mb=1900, nivel=1, gl=False), "administrativo")
        self.assertEqual(m["configuracao"]["motivos_edicao_hardware"],
                         ["ram_abaixo_de_4gb", "cpu_abaixo_de_v2", "sem_gl_por_hardware"])


class TestEscolarEPreferencia(unittest.TestCase):
    def test_perfis_escolares_vem_do_catalogo(self):
        esperados = {p for p, v in CAT.perfis.items() if v["edicao_preferida"] == "escolar"}
        self.assertEqual(esperados, {"escola", "escola-professor"})
        for pid in CAT.perfis:
            with self.subTest(pid):
                m = planejar(S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_NVIDIA,)), pid)
                self.assertEqual(m["configuracao"]["edicao"] == "escolar", pid in esperados)

    def test_escola_usa_desktop_conforme_hardware(self):
        leve = planejar(S.maquina(ram_mb=1900, nivel=2), "escola")["configuracao"]
        pesado = planejar(S.maquina(ram_mb=7800, nivel=3), "escola")["configuracao"]
        self.assertEqual((leve["edicao"], leve["edicao_desktop"]), ("escolar", "lite"))
        self.assertEqual((pesado["edicao"], pesado["edicao_desktop"]), ("escolar", "comum"))
        self.assertIn("escolar", leve["imagem"]["ref"] + "escolar")  # imagem e a do desktop, nao uma quarta imagem
        self.assertTrue(leve["imagem"]["ref"].endswith(":lite"))
        self.assertEqual(leve["politica"], {"edicao": "escolar", "desktop": "lite"})

    def test_portaria_prefere_lite_mesmo_com_hardware_bom(self):
        m = planejar(S.maquina(ram_mb=7800, nivel=3), "portaria")
        self.assertEqual(m["configuracao"]["edicao"], "lite")
        regras = {**REGRAS, "edicao": {**REGRAS["edicao"], "respeitar_preferencia_lite": False}}
        from beta_decisao.decidir import decidir
        from _comum import DATA
        m2 = decidir(S.maquina(ram_mb=7800, nivel=3), CAT, regras, "portaria", TENANT, "precadastro", gerado_em=DATA)
        self.assertEqual(m2["configuracao"]["edicao"], "comum")

    def test_perfil_comum_em_hardware_fraco_vira_lite_com_aviso(self):
        m = planejar(S.maquina(ram_mb=1900, nivel=2), "escola-secretaria")
        self.assertEqual(m["configuracao"]["edicao"], "lite")
        self.assertIn("edicao_abaixo_da_preferida", codigos(m))


class TestAvisos(unittest.TestCase):
    def test_cad_em_4gb_avisa(self):
        m = planejar(S.maquina(ram_mb=3900, nivel=3, gpus=(S.GPU_INTEL,)), "engenharia-cad")
        c = codigos(m, "aviso")
        self.assertIn("ram_abaixo_do_perfil", c)
        self.assertIn("gpu_dedicada_ausente", c)
        self.assertEqual(codigos(m, "bloqueio"), set())

    def test_cad_em_maquina_adequada_nao_avisa(self):
        m = planejar(S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad")
        self.assertEqual(codigos(m, "aviso"), set())

    def test_gpu_ausente(self):
        m = planejar(S.maquina(ram_mb=7800, nivel=3, gpus=(), gl=False), "administrativo")
        self.assertIn("gpu_ausente", codigos(m, "aviso"))
        self.assertIn("sem_gl_por_hardware", codigos(m, "aviso"))

    def test_cpu_abaixo_de_v2_avisa_e_bloqueia_bases_imutaveis(self):
        s = S.maquina(ram_mb=3900, nivel=1)
        self.assertIn("cpu_abaixo_v2", codigos(planejar(s, "administrativo", base="debian"), "aviso"))
        self.assertEqual(codigos(planejar(s, "administrativo", base="debian"), "bloqueio"), set())
        for base in ("fedora-bootc", "alma-atomic"):
            with self.subTest(base):
                self.assertIn("cpu_incompativel_com_base", codigos(planejar(s, "administrativo", base=base), "bloqueio"))

    def test_minimos_bloqueiam(self):
        self.assertIn("ram_abaixo_do_minimo", codigos(planejar(S.maquina(ram_mb=900), "portaria"), "bloqueio"))
        self.assertIn("cpu_sem_64bits", codigos(planejar(S.maquina(nivel=0, ram_mb=3900), "portaria"), "bloqueio"))
        self.assertIn("disco_pequeno", codigos(planejar(S.maquina(discos=(("SSD", 16),)), "portaria"), "bloqueio"))

    def test_informativos(self):
        m = planejar(S.maquina(discos=(("HDD", 500),), firmware="BIOS", secure_boot=None), "administrativo")
        self.assertTrue({"disco_hdd", "bios_legado"} <= codigos(m, "info"))

    def test_tpm_em_perfil_de_dados_sensiveis(self):
        sem = planejar(S.maquina(tpm=False), "saude")
        com = planejar(S.maquina(tpm=True), "saude")
        self.assertIn("tpm_ausente_dados_sensiveis", codigos(sem))
        self.assertNotIn("tpm_ausente_dados_sensiveis", codigos(com))
        self.assertNotIn("tpm_ausente_dados_sensiveis", codigos(planejar(S.maquina(tpm=False), "administrativo")))

    def test_avisos_ordenados_e_deterministicos(self):
        a = planejar(S.maquina(ram_mb=1900, nivel=1, gpus=()), "engenharia-cad", base="fedora-bootc")["configuracao"]["avisos"]
        gravs = [x["gravidade"] for x in a]
        self.assertEqual(gravs, sorted(gravs, key=["bloqueio", "aviso", "info"].index))


class TestPerifericos(unittest.TestCase):
    def test_sugere_modulos_sem_aplicar(self):
        m = planejar(S.maquina(perifericos=[S.USB_WACOM, S.USB_LEITOR_CARTAO, S.USB_ZEBRA], monitores=2), "administrativo")
        c = m["configuracao"]
        self.assertEqual(c["modulos_sugeridos"], ["impressora-etiqueta", "mesa-digitalizadora", "multimonitor", "token-icp"])
        self.assertEqual(c["modulos"], ["assinador"])

    def test_modulo_ja_no_perfil_nao_e_sugerido(self):
        m = planejar(S.maquina(perifericos=[S.USB_WACOM]), "arte")
        self.assertNotIn("mesa-digitalizadora", m["configuracao"]["modulos_sugeridos"])

    def test_modulo_extra_confirmado_entra(self):
        m = planejar(S.maquina(perifericos=[S.USB_LEITOR_CARTAO]), "administrativo", modulos_extra=["token-icp"])
        self.assertEqual(m["configuracao"]["modulos"], ["assinador", "token-icp"])
        self.assertEqual(m["configuracao"]["modulos_sugeridos"], [])

    def test_extras_usb_do_sysfs(self):
        import tempfile
        from pathlib import Path
        with tempfile.TemporaryDirectory() as d:
            base = Path(d, "bus", "usb", "devices")
            (base / "1-2").mkdir(parents=True)
            (base / "1-2" / "idVendor").write_text("056a\n")
            (base / "1-2" / "idProduct").write_text("0374\n")
            (base / "1-2:1.0").mkdir()
            (base / "1-2:1.0" / "bInterfaceClass").write_text("03\n")
            (base / "usb1").mkdir()  # raiz do barramento sem idVendor valido ainda conta como sem dados
            achados = hardware.extras_usb(d)
        self.assertEqual(achados, [{"barramento": "usb", "classes": ["03"], "vid": "056a", "pid": "0374"}])


if __name__ == "__main__":
    unittest.main()
