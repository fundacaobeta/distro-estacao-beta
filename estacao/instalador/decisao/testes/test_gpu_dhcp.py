"""GPU dedicada x integrada (APU AMD) e faixa da opcao DHCP de uso local (RFC 2132: 128 a 254)."""
import unittest

import sinteticos as S
from _comum import CAT, DATA, REGRAS, TENANT, codigos, decidir, planejar
from beta_decisao.erros import ErroDecisao
from beta_decisao.hardware import gpu_tipo
from beta_decisao.validar import validar_manifesto


def gpu(fab, modelo, **extra):
    return {"fabricante": fab, "modelo": modelo, "driver": None, "driver_versao": None, **extra}


class TestGpuTipo(unittest.TestCase):
    def test_apus_amd_nao_sao_dedicadas(self):
        for modelo in ("Radeon Vega 8 Graphics", "Radeon RX Vega 11 Graphics", "Radeon 780M", "Radeon Graphics",
                       "Radeon R5 Graphics", "Radeon 680M"):
            self.assertEqual(gpu_tipo([gpu("Advanced Micro Devices, Inc. [AMD/ATI]", modelo)]), "integrada", modelo)

    def test_placas_amd_sao_dedicadas(self):
        for modelo in ("Radeon RX 6600", "Radeon RX 580", "Radeon Pro WX 3200", "Radeon R9 290", "Radeon R7 260X"):
            self.assertEqual(gpu_tipo([gpu("AMD", modelo)]), "dedicada", modelo)

    def test_nvidia_dedicada_e_intel_integrada(self):
        self.assertEqual(gpu_tipo([S.GPU_NVIDIA]), "dedicada")
        self.assertEqual(gpu_tipo([S.GPU_INTEL]), "integrada")

    def test_sem_dado_e_desconhecida_nao_dedicada(self):
        # modelo "pci 1002:15d8" (o coletar.sh cai nisso sem lspci) e Intel Arc (pode ser iGPU ou placa)
        self.assertEqual(gpu_tipo([gpu("Advanced Micro Devices, Inc. [AMD/ATI]", "pci 1002:15d8")]), "desconhecida")
        self.assertEqual(gpu_tipo([gpu("Intel Corporation", "Arc A380")]), "desconhecida")

    def test_campo_tipo_do_coletor_vale_primeiro(self):
        self.assertEqual(gpu_tipo([gpu("AMD", "pci 1002:73ff", tipo="dedicada")]), "dedicada")
        self.assertEqual(gpu_tipo([gpu("AMD", "Radeon RX 6600", tipo="integrada")]), "integrada")

    def test_varias_gpus(self):
        self.assertEqual(gpu_tipo([S.GPU_INTEL, S.GPU_AMD]), "dedicada")
        self.assertEqual(gpu_tipo([S.GPU_INTEL, gpu("AMD", "pci 1002:1")]), "desconhecida")
        self.assertEqual(gpu_tipo([]), "nenhuma")


class TestRegraGpu(unittest.TestCase):
    def maq(self, g):
        return S.maquina(ram_mb=15800, nivel=3, gpus=(g,))

    def test_apu_amd_em_perfil_dedicado_avisa(self):
        m = planejar(self.maq(gpu("AMD", "Radeon Vega 8 Graphics")), "engenharia-cad")
        self.assertIn("gpu_dedicada_ausente", codigos(m, "aviso"))
        self.assertEqual(m["configuracao"]["hardware"]["gpu_tipo"], "integrada")
        self.assertEqual(m["configuracao"]["hardware"]["gpu_classe"], "amd")  # fabricante continua dito

    def test_gpu_desconhecida_pede_confirmacao_da_ti(self):
        m = planejar(self.maq(gpu("AMD", "pci 1002:15d8")), "engenharia-cad")
        c = codigos(m, "aviso")
        self.assertIn("gpu_dedicada_a_confirmar", c)
        self.assertNotIn("gpu_dedicada_ausente", c)
        self.assertEqual(m["configuracao"]["hardware"]["gpu_tipo"], "desconhecida")
        self.assertEqual(validar_manifesto(m, CAT), [])  # aviso, nao bloqueio

    def test_placa_amd_dedicada_nao_avisa(self):
        m = planejar(self.maq(S.GPU_AMD), "engenharia-cad")
        self.assertEqual(codigos(m, "aviso"), set())


class TestDhcpOpcao(unittest.TestCase):
    def gerar(self, opcao, descoberta="dhcp"):
        return decidir(S.maquina(), CAT, REGRAS, "administrativo", TENANT, "pergunta",
                       descoberta=descoberta, base="debian", gerado_em=DATA, dhcp_opcao=opcao)

    def test_faixa_do_rfc_2132(self):
        for ok in (128, 200, 224, 254):
            m = self.gerar(ok)
            self.assertEqual(m["origem"]["dhcp_opcao"], ok)
            self.assertEqual(validar_manifesto(m, CAT), [])

    def test_fora_da_faixa_recusa(self):
        for ruim in (0, 66, 127, 255, 256, -1, "224", True):
            with self.assertRaises(ErroDecisao, msg=repr(ruim)) as cx:
                self.gerar(ruim)
            self.assertEqual(cx.exception.codigo, "dhcp_opcao_invalida")

    def test_opcao_sem_dhcp_recusa(self):
        with self.assertRaises(ErroDecisao):
            self.gerar(224, descoberta="manual")

    def test_esquema_barra_opcao_fora_da_faixa(self):
        m = self.gerar(224)
        m["origem"]["dhcp_opcao"] = 100
        self.assertTrue(any("dhcp_opcao" in e for e in validar_manifesto(m, CAT)))

    def test_sem_opcao_o_manifesto_nao_ganha_campo(self):
        self.assertNotIn("dhcp_opcao", self.gerar(None)["origem"])


if __name__ == "__main__":
    unittest.main()
