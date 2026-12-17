"""Criterios de aceite do instalador que a regra de decisao e o manifesto permitem provar sem VM.

Todos os casos passam pela CLI `beta_plan plan` (a mesma entrada do instalador), com sondas de hardware
sinteticas no lugar de VMs e maquinas reais. Por isso os CA que falam de VM ficam `(parcial)`.
"""
import copy
import io
import json
import math
import os
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

import sinteticos as S
from _comum import CAT, DATA, ENDPOINT, REGRAS, TENANT_EXEMPLO, planejar
from beta_decisao import cli
from beta_decisao.validar import validar_manifesto
from test_respostas import DERIVADO, PIN, rodar_plan, roteiro


def plano_por_pergunta(sonda, familia, perfil):
    codigo, m, err = rodar_plan(sonda, "pergunta", roteiro(familia, perfil))
    assert codigo == 0, err
    return m


class TestSelecaoDeEdicaoPorHardware(unittest.TestCase):
    # CA1 estacao/instalador-e-provisionamento (parcial)
    # Parcial: a spec fala de VMs com 2, 3 e 8 GB. Aqui o hardware e uma sonda sintetica (RAM medida
    # um pouco abaixo da nominal, como numa VM) e o que se prova e a edicao que o instalador sugere.
    def test_2gb_lite_3gb_lite_8gb_com_aceleracao_comum_e_dois_hardwares_dois_resultados(self):
        vm2 = S.maquina(serial="VM-2GB", ram_mb=1900, nivel=2, gl=True)
        vm3 = S.maquina(serial="VM-3GB", ram_mb=2900, nivel=2, gl=True)
        vm8 = S.maquina(serial="VM-8GB", ram_mb=7800, nivel=3, gl=True, gpus=(S.GPU_NVIDIA,))
        for rotulo, sonda, esperado in (("2 GB", vm2, "lite"), ("3 GB", vm3, "lite"), ("8 GB com aceleracao", vm8, "comum")):
            with self.subTest(rotulo):
                m = plano_por_pergunta(sonda, "administracao", "administrativo")
                self.assertEqual(m["configuracao"]["edicao"], esperado)
        a = plano_por_pergunta(vm2, "administracao", "administrativo")
        b = plano_por_pergunta(vm8, "administracao", "administrativo")
        self.assertNotEqual(a["configuracao"]["edicao"], b["configuracao"]["edicao"])
        self.assertNotEqual(a["hash_configuracao"], b["hash_configuracao"])


class TestTabelaDeLimiares(unittest.TestCase):
    # CA11 estacao/instalador-e-provisionamento (parcial)
    # Parcial: a spec pede o teste tambem em VM e em maquinas reais do laboratorio. Aqui cada limiar de
    # `regras.json` e provado nos dois lados da fronteira com hardware sintetico, e a falta de OpenGL por
    # hardware (llvmpipe) leva a Lite mesmo com RAM e CPU de sobra.
    def edicao(self, **kw):
        return planejar(S.maquina(**kw), "administrativo")["configuracao"]["edicao"]

    def test_limiar_de_ram_nominal(self):
        lim = REGRAS["edicao"]["lite_se_ram_nominal_abaixo_gb"]
        self.assertEqual(lim, 4, "a tabela de limiares mudou: revise este teste e a spec")
        minimo = math.ceil(lim * 1024 * 0.85)  # menor RAM medida que ainda conta como 4 GB nominal (tolerancia 0,85)
        self.assertEqual(self.edicao(ram_mb=minimo - 1, nivel=3), "lite")
        self.assertEqual(self.edicao(ram_mb=minimo, nivel=3), "comum")

    def test_limiar_de_nivel_de_cpu(self):
        lim = REGRAS["edicao"]["cpu_nivel_min_comum"]
        self.assertEqual(lim, 2)
        self.assertEqual(self.edicao(ram_mb=7800, nivel=lim - 1), "lite")
        self.assertEqual(self.edicao(ram_mb=7800, nivel=lim), "comum")

    def test_sem_opengl_por_hardware_a_edicao_e_lite(self):
        self.assertTrue(REGRAS["edicao"]["lite_sem_gl_por_hardware"])
        self.assertEqual(self.edicao(ram_mb=15800, nivel=4, gl=False, gpus=(S.GPU_AMD,)), "lite")
        self.assertEqual(self.edicao(ram_mb=15800, nivel=4, gl=True, gpus=(S.GPU_AMD,)), "comum")
        m = planejar(S.maquina(ram_mb=15800, nivel=4, gl=False), "administrativo")
        self.assertIn("sem_gl_por_hardware", m["configuracao"]["motivos_edicao_hardware"])

    def test_regra_desligada_nao_forca_lite(self):
        from beta_decisao.decidir import decidir
        regras = {**REGRAS, "edicao": {**REGRAS["edicao"], "lite_sem_gl_por_hardware": False}}
        from _comum import CAT as C, TENANT, DATA as D
        m = decidir(S.maquina(ram_mb=15800, nivel=4, gl=False), C, regras, "administrativo", TENANT, "precadastro", base="debian", gerado_em=D)
        self.assertEqual(m["configuracao"]["edicao"], "comum")


class TestUsoEscolar(unittest.TestCase):
    # CA13 estacao/instalador-e-provisionamento (parcial)
    # Parcial: a segunda frase do CA (a VM instalada resolve DNS pelo filtro restrito) precisa de VM e do
    # filtro de DNS. Aqui se prova que o uso "escola ou laboratorio" gera o manifesto com `edicao: escolar`,
    # valido e sobre o desktop certo para o hardware.
    def test_escola_gera_edicao_escolar_no_manifesto(self):
        for rotulo, ram, nivel, desktop in (("2 GB", 1900, 2, "lite"), ("8 GB", 7800, 3, "comum")):
            with self.subTest(rotulo):
                m = plano_por_pergunta(S.maquina(serial="EDU-" + rotulo, ram_mb=ram, nivel=nivel), "educacao", "escola")
                c = m["configuracao"]
                self.assertEqual(c["edicao"], "escolar")
                self.assertEqual(c["edicao_desktop"], desktop)
                self.assertEqual(c["politica"], {"edicao": "escolar", "desktop": desktop})
                self.assertEqual(validar_manifesto(m, CAT), [])

    def test_laboratorio_tambem_e_escolar(self):
        escolares = {p for p, v in CAT.perfis.items() if v["edicao_preferida"] == "escolar"}
        self.assertTrue({"escola", "escola-professor"} <= escolares)
        for pid in escolares:
            m = planejar(S.maquina(ram_mb=7800, nivel=3), pid)
            self.assertEqual(m["configuracao"]["edicao"], "escolar", pid)


class TestPerguntaDeUso(unittest.TestCase):
    # CA2 estacao/instalador-e-provisionamento (parcial)
    # Parcial: a TUI roda aqui com entrada simulada, nao numa VM, e o registro do perfil e o que o instalador
    # entrega ao inventario (`registro-perfil`), nao o inventario em si.
    def test_pergunta_mostra_o_catalogo_e_o_perfil_vai_para_o_registro_do_inventario(self):
        saida = []
        from beta_decisao import pergunta
        hw = {"ram_nominal_gb": 4, "cpu_nivel": 2, "disco_tipo": "ssd", "firmware": "UEFI"}
        r = pergunta.perguntar(CAT, hw, "municipal", lambda p: "comum", [], lambda: PIN, DERIVADO,
                               iter(["educacao", "escola", "", "s"]).__next__, saida.append)
        texto = "\n".join(saida)
        self.assertIn("escola", texto)
        self.assertEqual(r.perfil, "escola")

        m = plano_por_pergunta(S.maquina(serial="EDU-1", ram_mb=3900), "educacao", "escola")
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            arq = Path(d, "m.json"); arq.write_text(json.dumps(m))
            out = io.StringIO()
            with redirect_stdout(out):
                self.assertEqual(cli.main(["registro-perfil", str(arq)]), 0)
        reg = json.loads(out.getvalue())
        self.assertEqual((reg["perfil"], reg["edicao"], reg["hash_configuracao"]), ("escola", "escolar", m["hash_configuracao"]))
        self.assertNotIn("EDU-1", out.getvalue(), "o registro nao leva o numero de serie")

    def test_servidor_nao_escolhe_nem_altera_o_perfil(self):
        # nenhuma via aceita o servidor; so TI (pergunta com PIN) ou pre-cadastro por serie
        with self.assertRaises(SystemExit), redirect_stderr(io.StringIO()):
            cli.montar_parser().parse_args(["plan", "--via", "servidor"])
        # sem PIN da TI a pergunta nao chega a escolher perfil
        with self.assertRaises(Exception):
            rodar_plan(S.maquina(), "pergunta", roteiro("educacao", "escola"), pin="pin-errado-1234")
        # o manifesto recebido do servidor com o perfil trocado e recusado pelo hash
        m = plano_por_pergunta(S.maquina(serial="EDU-2", ram_mb=3900), "educacao", "escola")
        adulterado = copy.deepcopy(m)
        adulterado["configuracao"]["perfil"]["id"] = "administrativo"
        self.assertTrue(any(e.startswith("hash:") for e in validar_manifesto(adulterado, CAT)))


if __name__ == "__main__":
    unittest.main()
