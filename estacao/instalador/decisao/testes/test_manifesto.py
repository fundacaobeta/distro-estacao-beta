"""Manifesto beta.instalacao/v1: hash, validacao, forcar edicao, vias e endpoint (R4, R5, R7, CA3, CA5)."""
import copy
import unittest

import sinteticos as S
from _comum import CAT, DATA, ENDPOINT, REGRAS, TENANT, codigos, decidir, planejar
from beta_decisao.decidir import bloqueios, hash_configuracao
from beta_decisao.erros import ErroDecisao
from beta_decisao.validar import validar_manifesto


class TestHashEValidacao(unittest.TestCase):
    def setUp(self):
        self.m = planejar(S.maquina(ram_mb=3900), "administrativo", base="fedora-bootc")

    def test_valido(self):
        self.assertEqual(validar_manifesto(self.m, CAT), [])

    def test_mesmo_hardware_e_perfil_mesmo_hash(self):
        a = planejar(S.maquina(serial="A-1"), "saude")
        b = planejar(S.maquina(serial="B-2"), "saude")
        self.assertEqual(a["hash_configuracao"], b["hash_configuracao"])  # o hash nao depende da maquina

    def test_hash_muda_com_perfil_edicao_modulo_e_hardware(self):
        base = self.m["hash_configuracao"]
        outros = [
            planejar(S.maquina(ram_mb=3900), "financeiro-contabil", base="fedora-bootc"),
            planejar(S.maquina(ram_mb=1900), "administrativo", base="fedora-bootc"),
            planejar(S.maquina(ram_mb=3900), "administrativo", base="fedora-bootc", modulos_extra=["token-icp"]),
            planejar(S.maquina(ram_mb=3900), "administrativo", base="alma-atomic"),
        ]
        for o in outros:
            self.assertNotEqual(o["hash_configuracao"], base)

    def test_hash_e_do_json_canonico(self):
        self.assertEqual(self.m["hash_configuracao"], hash_configuracao(self.m["configuracao"]))
        self.assertEqual(len(self.m["hash_configuracao"]), 64)

    # CA5 estacao/instalador-e-provisionamento
    def test_manifesto_adulterado_e_recusado(self):
        adulterados = []
        m = copy.deepcopy(self.m); m["configuracao"]["modulos"].append("dicom"); adulterados.append(("modulo", m))
        m = copy.deepcopy(self.m); m["configuracao"]["edicao"] = "lite"; adulterados.append(("edicao", m))
        m = copy.deepcopy(self.m); m["configuracao"]["tenant"]["endpoint_implantacao"] = "https://x.invalid"; adulterados.append(("endpoint", m))
        m = copy.deepcopy(self.m); m["configuracao"]["avisos"] = []; m["configuracao"]["avisos"].append({"codigo": "x", "gravidade": "info", "mensagem": "m"}); adulterados.append(("avisos", m))
        for nome, m in adulterados:
            with self.subTest(nome):
                self.assertTrue(any(e.startswith("hash:") for e in validar_manifesto(m, CAT)), validar_manifesto(m, CAT))

    def test_adulterado_com_hash_refeito_ainda_falha_no_catalogo(self):
        m = copy.deepcopy(self.m)
        m["configuracao"]["perfil"]["ram_min_gb"] = 1  # afrouxa o minimo do perfil
        m["hash_configuracao"] = hash_configuracao(m["configuracao"])
        self.assertTrue(any("ram_min_gb" in e for e in validar_manifesto(m, CAT)))
        m = copy.deepcopy(self.m)
        m["configuracao"]["modulos"] = ["modulo-que-nao-existe"]
        m["hash_configuracao"] = hash_configuracao(m["configuracao"])
        self.assertTrue(validar_manifesto(m, CAT))

    def test_esquema_recusa_campo_extra_e_falta(self):
        m = copy.deepcopy(self.m); m["configuracao"]["senha"] = "x"
        self.assertTrue(any(e.startswith("esquema:") for e in validar_manifesto(m, CAT)))
        m = copy.deepcopy(self.m); del m["origem"]
        self.assertTrue(any(e.startswith("esquema:") for e in validar_manifesto(m, CAT)))
        m = copy.deepcopy(self.m); m["configuracao"]["edicao"] = "ultra"
        self.assertTrue(validar_manifesto(m, CAT))

    def test_assinado_exige_valor(self):
        m = copy.deepcopy(self.m); m["assinatura"]["estado"] = "assinado"
        self.assertTrue(any(e.startswith("esquema:") for e in validar_manifesto(m, CAT)))

    def test_todos_os_perfis_geram_manifesto_valido(self):
        rico = S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_NVIDIA,))
        for pid in CAT.perfis:
            with self.subTest(pid):
                m = planejar(rico, pid, base="fedora-bootc")
                self.assertEqual(validar_manifesto(m, CAT), [])
                self.assertEqual(bloqueios(m), [])
                self.assertEqual(m["configuracao"]["perfil"]["modulos"], CAT.perfis[pid]["modulos"])

    def test_sem_serial_nem_segredo_no_manifesto(self):
        texto = str(planejar(S.maquina(serial="EXEMPLO-SECRETO-9"), "administrativo"))
        self.assertNotIn("EXEMPLO-SECRETO-9", texto)
        for proibido in ("password", "senha", "pbkdf2", "BEGIN"):
            self.assertNotIn(proibido, texto)


class TestVias(unittest.TestCase):
    def test_servidor_nao_escolhe_perfil(self):
        for via in ("servidor", "rede", "endpoint", "", None):
            with self.subTest(via):
                with self.assertRaises(ErroDecisao) as cm:
                    planejar(S.maquina(), "administrativo", via=via)
                self.assertEqual(cm.exception.codigo, "via_nao_permitida")

    def test_tenant_nao_injeta_perfil(self):
        t = {**TENANT, "perfil": "dicom", "modulos": ["dicom"], "edicao": "lite"}
        m = planejar(S.maquina(), "administrativo", tenant=t)
        self.assertEqual(m["configuracao"]["perfil"]["id"], "administrativo")
        self.assertNotIn("dicom", m["configuracao"]["modulos"])

    def test_perfil_ou_modulo_desconhecido(self):
        with self.assertRaises(ErroDecisao):
            planejar(S.maquina(), "perfil-que-nao-existe")
        with self.assertRaises(ErroDecisao):
            planejar(S.maquina(), "administrativo", modulos_extra=["inexistente"])

    def test_endpoint(self):
        casos = [
            (ENDPOINT, False),
            ("https://betim-exemplo.mg.gov.br", False),
            ("http://implantacao.betim-exemplo.mg.gov.br", True),      # sem TLS
            ("https://implantacao.betim-exemplo.mg.gov.br.mal.invalid", True),  # sufixo enganoso
            ("https://evilbetim-exemplo.mg.gov.br", True),             # nao e subdominio
            ("https://10.0.0.5", True),                                 # DHCP falso por IP
        ]
        for url, bloqueia in casos:
            with self.subTest(url):
                m = planejar(S.maquina(), "administrativo", tenant={**TENANT, "endpoint_implantacao": url})
                self.assertEqual("endpoint_fora_do_dominio" in codigos(m, "bloqueio"), bloqueia)

    def test_perfil_fora_da_esfera(self):
        outro = {**TENANT, "esfera": "federal"}
        ids = [p for p, v in CAT.perfis.items() if "federal" not in v["esferas"]]
        if ids:
            self.assertIn("perfil_fora_da_esfera", codigos(planejar(S.maquina(), ids[0], tenant=outro), "bloqueio"))


class TestForcarEdicao(unittest.TestCase):
    def test_sem_justificativa_recusa(self):
        with self.assertRaises(ErroDecisao) as cm:
            planejar(S.maquina(ram_mb=7800, nivel=3), "administrativo", edicao_forcada="lite")
        self.assertEqual(cm.exception.codigo, "justificativa_ausente")

    def test_forca_registra_motivo_e_entra_no_hash(self):
        normal = planejar(S.maquina(ram_mb=7800, nivel=3), "administrativo")
        forc = planejar(S.maquina(ram_mb=7800, nivel=3), "administrativo", edicao_forcada="lite", justificativa="monitor antigo, preferencia da TI")
        self.assertEqual(forc["configuracao"]["edicao"], "lite")
        self.assertEqual(forc["origem"]["edicao_forcada"], {"de": "comum", "para": "lite", "justificativa": "monitor antigo, preferencia da TI"})
        self.assertNotEqual(normal["hash_configuracao"], forc["hash_configuracao"])
        self.assertEqual(validar_manifesto(forc, CAT), [])

    def test_forcar_o_que_ja_e_sugerido_nao_registra(self):
        m = planejar(S.maquina(ram_mb=7800, nivel=3), "administrativo", edicao_forcada="comum")
        self.assertIsNone(m["origem"]["edicao_forcada"])

    def test_forcar_comum_em_hardware_fraco_avisa(self):
        m = planejar(S.maquina(ram_mb=1900, nivel=2), "portaria", edicao_forcada="comum", justificativa="teste")
        self.assertEqual(m["configuracao"]["edicao"], "comum")
        self.assertIn("edicao_forcada_acima_do_hardware", codigos(m, "aviso"))

    def test_edicao_invalida(self):
        with self.assertRaises(ErroDecisao):
            planejar(S.maquina(), "administrativo", edicao_forcada="ultra", justificativa="x")

    def test_forcar_escolar(self):
        m = planejar(S.maquina(ram_mb=1900, nivel=2), "administrativo", edicao_forcada="escolar", justificativa="laboratorio da secretaria")
        self.assertEqual((m["configuracao"]["edicao"], m["configuracao"]["edicao_desktop"]), ("escolar", "lite"))
        self.assertEqual(validar_manifesto(m, CAT), [])


if __name__ == "__main__":
    unittest.main()
