import unittest

import _util  # noqa: F401  (ajusta sys.path)
import compor
from compor import ErroComposicao, compor as compor_camadas

NUCLEO_CAMADA, REGRAS = compor.carregar_nucleo(_util.NUCLEO)


def com(*camadas):
    return compor_camadas([("nucleo", NUCLEO_CAMADA), *camadas], REGRAS)


def rejeitado(*camadas):
    with unittest.TestCase().assertRaises(ErroComposicao) as ctx:
        com(*camadas)
    return "\n".join(str(v) for v in ctx.exception.violacoes)


class TravasSoReforcam(unittest.TestCase):
    """CA2: camada inferior nao afrouxa trava; camada inferior substitui padrao."""

    # CA2 gestao/configuracao-como-codigo (barra camada inferior afrouxando trava)
    def test_secretaria_nao_libera_flatpak_de_usuario(self):
        msg = rejeitado(("orgao", {}), ("secretaria", {"travas": {"flatpak_usuario": "permitir"}}))
        self.assertIn("flatpak_usuario", msg)
        self.assertIn("afrouxar", msg)
        self.assertIn("secretaria", msg)

    def test_maquina_nao_libera_instalacao_sem_ti(self):
        msg = rejeitado(("orgao", {}), ("maquina", {"travas": {"instalacao_sem_ti": "permitir"}}))
        self.assertIn("instalacao_sem_ti", msg)

    def test_orgao_nao_afrouxa_usb(self):
        msg = rejeitado(("orgao", {"travas": {"usb": "liberar"}}))
        self.assertIn("travas.usb", msg)
        self.assertIn("'bloquear-por-padrao'", msg)

    def test_orgao_nao_da_sudo(self):
        self.assertIn("sudo_local", rejeitado(("orgao", {"travas": {"sudo_local": "sim"}})))

    def test_nao_remove_trava_com_null(self):
        self.assertIn("removeu", rejeitado(("orgao", {"travas": {"usb": None}})))
        self.assertIn("removeu", rejeitado(("orgao", {"travas": None})))

    def test_valores_fixos_nao_mudam(self):
        self.assertIn("navegador.base", rejeitado(("orgao", {"navegador": {"base": "firefox"}})))
        self.assertIn("escritorio.suite", rejeitado(("orgao", {"escritorio": {"suite": "libreoffice"}})))
        self.assertIn("licencas.custo_zero", rejeitado(("orgao", {"licencas": {"custo_zero": False}})))

    def test_numeros_respeitam_minimo_e_maximo(self):
        self.assertIn("2048", rejeitado(("orgao", {"edicoes": {"requisitos": {"ram_minima_mb": 1024}}})))
        self.assertIn("maximo", rejeitado(("orgao", {"identidade": {"sessao": {"maxima_horas": 12}}})))
        self.assertIn("minimo", rejeitado(("orgao", {"backup": {"retencao_dias": 3}})))

    def test_conjunto_minimo_de_mfa_nao_perde_itens(self):
        msg = rejeitado(("orgao", {"identidade": {"mfa": {"exigir_para": ["beta-ti"]}}}))
        self.assertIn("beta-suporte", msg)

    def test_valor_desconhecido_em_ordem_e_rejeitado(self):
        self.assertIn("desconhecido", rejeitado(("orgao", {"travas": {"usb": "talvez"}})))

    def test_inferior_nao_afrouxa_reforco_do_orgao(self):
        # o orgao reforca usb; a secretaria volta ao piso do nucleo: ainda e afrouxar
        msg = rejeitado(("orgao", {"travas": {"usb": "bloquear"}}), ("secretaria", {"travas": {"usb": "bloquear-por-padrao"}}))
        self.assertIn("'bloquear'", msg)

    def test_reforcar_e_permitido(self):
        r = com(("orgao", {"travas": {"usb": "bloquear"}}), ("secretaria", {"travas": {"sudo_local": "nao"}}),
                ("maquina", {"travas": {"usb": "bloquear"}}))
        self.assertEqual(r["travas"]["usb"], "bloquear")
        r = com(("orgao", {"identidade": {"mfa": {"exigir_para": ["beta-ti", "beta-admin-tenant", "beta-suporte", "org-x"]},
                                          "sessao": {"maxima_horas": 4}}}))
        self.assertEqual(r["identidade"]["sessao"]["maxima_horas"], 4)

    def test_todas_as_violacoes_sao_listadas(self):
        msg = rejeitado(("orgao", {"travas": {"usb": "liberar", "sudo_local": "sim"}}))
        self.assertIn("travas.usb", msg)
        self.assertIn("travas.sudo_local", msg)

    # CA2 gestao/configuracao-como-codigo (camada inferior substitui padrao)
    def test_substituir_padrao_funciona(self):
        r = com(("estado", {"localizacao": {"fuso": "America/Rio_Branco"}}),
                ("orgao", {"agente_pull": {"intervalo_horas": 4}}),
                ("secretaria", {"navegador": {"sites_liberados": ["a.gov.br"]}}))
        self.assertEqual(r["localizacao"]["fuso"], "America/Rio_Branco")
        self.assertEqual(r["agente_pull"]["intervalo_horas"], 4)
        self.assertEqual(r["agente_pull"]["atraso_aleatorio_min"], 15)  # herdado
        self.assertEqual(r["navegador"]["sites_liberados"], ["a.gov.br"])
        self.assertEqual(r["navegador"]["base"], "chromium")  # trava preservada

    def test_nucleo_com_valores_travados_nao_muda(self):
        r = com()
        self.assertEqual(r["travas"]["instalacao_sem_ti"], "bloquear")
        self.assertEqual(r["navegador"]["base"], "chromium")
        self.assertEqual(r["escritorio"]["suite"], "artcraft")
        self.assertIs(r["licencas"]["custo_zero"], True)


class EscopoEOrdem(unittest.TestCase):
    def test_secretaria_nao_mexe_em_identidade(self):
        self.assertIn("nao pode alterar", rejeitado(("orgao", {}), ("secretaria", {"identidade": {"realm": "x"}})))

    def test_maquina_nao_mexe_em_apps(self):
        self.assertIn("apps", rejeitado(("orgao", {}), ("maquina", {"apps": ["x"]})))

    def test_ordem_das_camadas(self):
        with self.assertRaises(ErroComposicao):
            compor_camadas([("nucleo", NUCLEO_CAMADA), ("secretaria", {}), ("orgao", {})], REGRAS)
        with self.assertRaises(ErroComposicao):
            compor_camadas([("orgao", {}), ("nucleo", NUCLEO_CAMADA)], REGRAS)

    def test_padrao_nao_pode_repetir_trava(self):
        t = _util.TenantTemporario()
        self.addCleanup(t.limpar)
        import shutil
        nuc = t.raiz.parent / "nucleo"
        shutil.copytree(_util.NUCLEO, nuc)
        (nuc / "padroes.yaml").write_text((nuc / "padroes.yaml").read_text() + "\ntravas:\n  usb: liberar\n")
        with self.assertRaises(ErroComposicao):
            compor.carregar_nucleo(nuc)

    def test_mesclar_nao_altera_entrada(self):
        a = {"x": {"y": 1}}
        b = {"x": {"z": 2}}
        r = compor.mesclar(a, b)
        self.assertEqual(r, {"x": {"y": 1, "z": 2}})
        self.assertEqual(a, {"x": {"y": 1}})

    def test_hash_do_nucleo_e_estavel(self):
        self.assertEqual(compor.hash_nucleo(_util.NUCLEO), compor.hash_nucleo(_util.NUCLEO))


class TenantCompleto(unittest.TestCase):
    def setUp(self):
        self.t = _util.TenantTemporario()
        self.addCleanup(self.t.limpar)

    def test_exemplo_compoe_orgao_secretarias_e_maquinas(self):
        c = compor.compor_tenant(self.t.raiz, _util.NUCLEO)
        self.assertEqual(set(c.secretarias), {"administracao", "saude", "educacao", "atendimento"})
        self.assertEqual(len(c.maquinas), 5)
        self.assertEqual(c.secretarias["saude"]["travas"]["usb"], "bloquear")
        self.assertEqual(c.orgao["travas"]["usb"], "bloquear-por-padrao")
        self.assertEqual(c.maquinas["bt-saude-0002"]["contexto"], {"secretaria": "saude", "maquina": "bt-saude-0002"})

    def test_arquivo_de_secretaria_afrouxando_trava_e_barrado(self):
        self.t.escrever("secretarias/educacao.yaml", {"travas": {"flatpak_usuario": "permitir"}})
        with self.assertRaises(ErroComposicao) as ctx:
            compor.compor_tenant(self.t.raiz, _util.NUCLEO)
        self.assertIn("secretaria:educacao", str(ctx.exception))

    def test_maquina_afrouxando_trava_e_barrada(self):
        def f(d):
            d["maquinas"][0]["config"] = {"travas": {"usb": "liberar"}}
        self.t.editar("maquinas/inventario.yaml", f)
        with self.assertRaises(ErroComposicao) as ctx:
            compor.compor_tenant(self.t.raiz, _util.NUCLEO)
        self.assertIn("maquina:bt-adm-0001", str(ctx.exception))

    def test_maquina_com_secretaria_inexistente(self):
        def f(d):
            d["maquinas"][0]["secretaria"] = "fantasma"
        self.t.editar("maquinas/inventario.yaml", f)
        with self.assertRaises(ErroComposicao):
            compor.compor_tenant(self.t.raiz, _util.NUCLEO)

    def test_camada_de_consorcio_entra_entre_estado_e_orgao(self):
        cons = self.t.raiz.parent / "consorcio.yaml"
        cons.write_text("agente_pull: { intervalo_horas: 6, atraso_aleatorio_min: 10 }\ntravas: { usb: bloquear }\n")
        self.t.editar("tenant.yaml", lambda d: (d["agente_pull"].pop("intervalo_horas"), d["travas"].pop("usb")))
        c = compor.compor_tenant(self.t.raiz, _util.NUCLEO, cons)
        self.assertEqual(c.orgao["agente_pull"]["intervalo_horas"], 6)
        self.assertEqual(c.orgao["travas"]["usb"], "bloquear")

    def test_orgao_nao_afrouxa_trava_do_consorcio(self):
        cons = self.t.raiz.parent / "consorcio.yaml"
        cons.write_text("travas: { usb: bloquear }\n")
        with self.assertRaises(ErroComposicao) as ctx:
            compor.compor_tenant(self.t.raiz, _util.NUCLEO, cons)
        self.assertIn("orgao", str(ctx.exception))


if __name__ == "__main__":
    unittest.main()
