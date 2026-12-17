"""Quem responde (PIN da TI, pre-cadastro, pergunta) e equivalencia entre as vias (R4, R5, CA2, CA3, CA6)."""
import io
import json
import os
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

import sinteticos as S
from _comum import CAT, DATA, ENDPOINT, REGRAS, TENANT_EXEMPLO
from beta_decisao import cli, precadastro, ti
from beta_decisao.erros import ErroAutenticacao, ErroCancelado, ErroDecisao, ErroPrecadastro

INV = REGRAS["seriais_invalidos"]
PIN = "482913-teste"
DERIVADO = ti.gerar_hash_pin(PIN, iteracoes=1000)  # iteracoes baixas so para o teste ser rapido


class TestPin(unittest.TestCase):
    def test_pin_certo_e_errado(self):
        self.assertTrue(ti.verificar_pin(PIN, DERIVADO))
        self.assertFalse(ti.verificar_pin("outro-pin", DERIVADO))
        self.assertFalse(ti.verificar_pin("", DERIVADO))

    def test_derivado_tem_sal_e_nao_contem_o_pin(self):
        outro = ti.gerar_hash_pin(PIN, iteracoes=1000)
        self.assertNotEqual(DERIVADO, outro)
        self.assertNotIn(PIN, DERIVADO)
        self.assertTrue(DERIVADO.startswith("pbkdf2-sha256$1000$"))

    def test_derivado_malformado_nao_autentica(self):
        for ruim in ("", "x", "md5$1$aa$bb", "pbkdf2-sha256$a$b$c", None):
            self.assertFalse(ti.verificar_pin(PIN, ruim))

    def test_pin_fraco_recusado(self):
        with self.assertRaises(ErroDecisao):
            ti.gerar_hash_pin("123")

    def test_falha_fechada_apos_tres_tentativas(self):
        tentativas = iter(["a", "b", "c", PIN])
        with self.assertRaises(ErroAutenticacao):
            ti.autenticar(lambda: next(tentativas), DERIVADO)
        self.assertEqual(next(tentativas), PIN)  # a quarta nem foi lida

    def test_configuracao_ausente_falha(self):
        with self.assertRaises(ErroAutenticacao):
            ti.derivado_configurado({})
        self.assertEqual(ti.derivado_configurado({"BETA_TI_PIN_HASH": " x "}), "x")
        with tempfile.TemporaryDirectory() as d:
            arq = Path(d, "ti.hash"); arq.write_text(DERIVADO + "\n")
            self.assertEqual(ti.derivado_configurado({"BETA_TI_PIN_ARQ": str(arq)}), DERIVADO)


class TestPrecadastro(unittest.TestCase):
    def escrever(self, d, nome, texto):
        p = Path(d, nome); p.write_text(texto, encoding="utf-8"); return p

    def test_csv_e_json_equivalentes(self):
        with tempfile.TemporaryDirectory() as d:
            c = self.escrever(d, "p.csv", "serial,perfil,modulos_extra\n abc-1 ,escola,token-icp;assinador\n")
            j = self.escrever(d, "p.json", json.dumps({"esquema": "beta.precadastro/v1", "maquinas": [
                {"serial": "ABC-1", "perfil": "escola", "modulos_extra": ["assinador", "token-icp"]}]}))
            self.assertEqual(precadastro.carregar(c), precadastro.carregar(j))

    def test_serie_duplicada_derruba_o_arquivo(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.escrever(d, "p.csv", "serial,perfil\nA-1,escola\na-1,portaria\n")
            with self.assertRaises(ErroPrecadastro) as cm:
                precadastro.carregar(p)
            self.assertEqual(cm.exception.codigo, "serie_duplicada")

    def test_seriais_genericos(self):
        with tempfile.TemporaryDirectory() as d:
            p = self.escrever(d, "p.csv", "serial,perfil\nTo Be Filled By O.E.M.,escola\n")
            with self.assertRaises(ErroPrecadastro):
                precadastro.carregar(p, None, INV)
        tabela = {"A-1": {}}
        for s in (None, "", "  ", "Default string", "To Be Filled By O.E.M.", "0"):
            with self.subTest(s):
                with self.assertRaises(ErroPrecadastro) as cm:
                    precadastro.buscar(tabela, s, INV)
                self.assertEqual(cm.exception.codigo, "serie_invalida")

    def test_serie_ausente(self):
        with self.assertRaises(ErroPrecadastro) as cm:
            precadastro.buscar({"A-1": {}}, "B-2", INV)
        self.assertEqual(cm.exception.codigo, "serie_ausente")

    def test_sha256_do_arquivo(self):
        import hashlib
        with tempfile.TemporaryDirectory() as d:
            p = self.escrever(d, "p.csv", "serial,perfil\nA-1,escola\n")
            h = hashlib.sha256(p.read_bytes()).hexdigest()
            precadastro.carregar(p, h)
            p.write_text("serial,perfil\nA-1,dicom\n")  # adulterado depois de a TI anotar o hash
            with self.assertRaises(ErroPrecadastro) as cm:
                precadastro.carregar(p, h)
            self.assertEqual(cm.exception.codigo, "precadastro_adulterado")


def rodar_plan(sonda, via, respostas=None, pre=None, extra=(), pin=PIN, base="debian"):
    """Roda `beta_plan plan` em processo (sem subprocesso). Devolve (codigo, manifesto, stderr)."""
    with tempfile.TemporaryDirectory() as d:
        arq_sonda = Path(d, "sonda.json"); arq_sonda.write_text(json.dumps(sonda))
        saida = Path(d, "m.json")
        argv = ["plan", "--sonda", str(arq_sonda), "--via", via, "--tenant", str(TENANT_EXEMPLO),
                "--endpoint", ENDPOINT, "--base", base, "--data", DATA, "--saida", str(saida), *extra]
        if pre is not None:
            arq = Path(d, "pre.csv"); arq.write_text(pre); argv += ["--precadastro", str(arq)]
        args = cli.montar_parser().parse_args(argv)
        it = iter(respostas or [])

        def entrada():
            try:
                return next(it)
            except StopIteration:
                raise EOFError  # como o stdin esgotado
        err, out = io.StringIO(), io.StringIO()
        with mock.patch.dict(os.environ, {"BETA_TI_PIN_HASH": DERIVADO}), redirect_stderr(err), redirect_stdout(out):
            codigo = cli.cmd_plan(args, entrada=entrada, saida=print, ler_pin=lambda: pin)
        m = json.loads(saida.read_text())
        return codigo, m, err.getvalue()


def roteiro(familia, perfil, extras=(), edicao="", justificativa=None):
    """Respostas digitadas na TUI, na ordem das perguntas."""
    fam = CAT.familias("municipal").index(familia) + 1
    perf = CAT.ids("municipal", familia).index(perfil) + 1
    r = [str(fam), str(perf), *extras, edicao]
    if justificativa is not None:
        r.append(justificativa)
    r.append("s")
    return r


class TestEquivalencia(unittest.TestCase):
    """CA3: a mesma maquina instalada por pergunta e por pre-cadastro gera o mesmo manifesto (hash igual)."""

    CASOS = [
        ("2 GB escola", S.maquina(serial="EXEMPLO-EDU-0001", ram_mb=1900), "educacao", "escola", [], "", None, ""),
        ("4 GB administrativo", S.maquina(serial="EXEMPLO-ADM-0001", ram_mb=3900), "administracao", "administrativo", [], "", None, ""),
        ("8 GB GPU saude", S.maquina(serial="EXEMPLO-SAU-0001", ram_mb=7800, nivel=3, gpus=(S.GPU_NVIDIA,)), "saude", "saude", [], "", None, ""),
        ("CAD em 4 GB (com avisos)", S.maquina(serial="EXEMPLO-ENG-0001", ram_mb=3900), "engenharia", "engenharia-cad", [], "", None, ""),
        ("modulo extra confirmado", S.maquina(serial="EXEMPLO-ADM-0002", perifericos=[S.USB_LEITOR_CARTAO]), "administracao", "administrativo",
         ["token-icp"], "", None, "token-icp"),
        ("edicao forcada", S.maquina(serial="EXEMPLO-ADM-0003", ram_mb=7800, nivel=3), "administracao", "administrativo", [], "lite", "monitor antigo", "lite"),
    ]

    # CA3 estacao/instalador-e-provisionamento
    def test_pergunta_e_precadastro_geram_o_mesmo_hash(self):
        for rotulo, sonda, fam, perfil, resp_mod, ed, just, extra_pre in self.CASOS:
            with self.subTest(rotulo):
                serial = sonda["inventario"]["serial"]
                linha = "%s,%s,%s,%s,%s\n" % (serial, perfil, extra_pre if extra_pre == "token-icp" else "", ed, just or "")
                pre = "serial,perfil,modulos_extra,edicao_forcada,justificativa\n" + linha
                cod_p, mp, _ = rodar_plan(sonda, "pergunta", roteiro(fam, perfil, ["s"] * len(resp_mod), ed, just))
                cod_c, mc, _ = rodar_plan(sonda, "precadastro", pre=pre)
                self.assertEqual(cod_p, cod_c)
                self.assertEqual(mp["hash_configuracao"], mc["hash_configuracao"])
                self.assertEqual(mp["configuracao"], mc["configuracao"])
                self.assertEqual(mp["origem"]["via"], "pergunta")
                self.assertEqual(mc["origem"]["via"], "precadastro")
                # fora `via` e `operador`, a auditoria e igual
                for m in (mp, mc):
                    m["origem"].pop("via"); m["origem"].pop("operador")
                self.assertEqual(mp, mc)

    def test_perfil_igual_em_hardware_diferente_nao_confunde(self):
        a = rodar_plan(S.maquina(serial="X-1", ram_mb=1900), "precadastro", pre="serial,perfil\nX-1,administrativo\n")[1]
        b = rodar_plan(S.maquina(serial="X-1", ram_mb=7800, nivel=3), "precadastro", pre="serial,perfil\nX-1,administrativo\n")[1]
        self.assertEqual((a["configuracao"]["edicao"], b["configuracao"]["edicao"]), ("lite", "comum"))
        self.assertNotEqual(a["hash_configuracao"], b["hash_configuracao"])


class TestPergunta(unittest.TestCase):
    def test_pin_errado_nao_pergunta_nada(self):
        with self.assertRaises(ErroAutenticacao):
            rodar_plan(S.maquina(), "pergunta", ["1"], pin="pin-errado")

    def test_sem_configuracao_da_ti_nao_ha_pergunta(self):
        with tempfile.TemporaryDirectory() as d:
            sonda = Path(d, "s.json"); sonda.write_text(json.dumps(S.maquina()))
            args = cli.montar_parser().parse_args(["plan", "--sonda", str(sonda), "--via", "pergunta"])
            with mock.patch.dict(os.environ, {}, clear=True), self.assertRaises(ErroAutenticacao):
                cli.cmd_plan(args, entrada=lambda: "1", saida=print, ler_pin=lambda: PIN)

    def test_entrada_invalida_repete_e_cancelar_sai(self):
        r = ["99", "xyz"] + roteiro("educacao", "escola")
        codigo, m, _ = rodar_plan(S.maquina(ram_mb=1900), "pergunta", r)
        self.assertEqual(m["configuracao"]["perfil"]["id"], "escola")
        with self.assertRaises(ErroCancelado):
            rodar_plan(S.maquina(), "pergunta", ["q"])
        with self.assertRaises(ErroCancelado):
            rodar_plan(S.maquina(), "pergunta", roteiro("educacao", "escola")[:-1] + ["n"])

    def test_entrada_encerrada_cancela_sem_traceback(self):
        with self.assertRaises(ErroCancelado):
            rodar_plan(S.maquina(), "pergunta", [])

    def test_aceita_nome_no_lugar_do_numero(self):
        codigo, m, _ = rodar_plan(S.maquina(), "pergunta", ["educacao", "escola-professor", "", "s"])
        self.assertEqual(m["configuracao"]["perfil"]["id"], "escola-professor")

    def test_forcar_edicao_sem_justificativa_recusa(self):
        with self.assertRaises(ErroDecisao):
            rodar_plan(S.maquina(ram_mb=7800, nivel=3), "pergunta", roteiro("administracao", "administrativo", [], "lite", ""))

    def test_perguntas_so_mostram_perfis_da_esfera(self):
        from beta_decisao import pergunta
        saida = []
        hw = {"ram_nominal_gb": 4, "cpu_nivel": 2, "disco_tipo": "ssd", "firmware": "UEFI"}
        self.assertIn("saude", CAT.familias("federal"))
        with self.assertRaises(ErroCancelado):
            pergunta.perguntar(CAT, hw, "federal", lambda p: "comum", [], lambda: PIN, DERIVADO,
                               iter(["saude", "q"]).__next__, saida.append)
        listados = [l.split(")")[1].split(":")[0].strip() for l in saida if l.startswith("  ") and ": " in l]
        self.assertTrue(listados)
        self.assertNotIn("saude", listados)           # perfil so municipal e estadual
        self.assertIn("hospital-assistencial", listados)
        self.assertEqual(set(listados), set(CAT.ids("federal", "saude")))

    def test_servidor_nao_e_via_da_cli(self):
        with self.assertRaises(SystemExit), redirect_stderr(io.StringIO()):
            cli.montar_parser().parse_args(["plan", "--via", "servidor"])


class TestCodigoDeSaida(unittest.TestCase):
    def test_bloqueio_sai_com_3_e_grava_o_manifesto(self):
        codigo, m, err = rodar_plan(S.maquina(ram_mb=3900, nivel=1), "precadastro", pre="serial,perfil\nEXEMPLO-TESTE-0001,administrativo\n", base="fedora-bootc")
        self.assertEqual(codigo, 3)
        self.assertIn("cpu_incompativel_com_base", err)

    def test_serie_fora_do_precadastro_pede_pergunta(self):
        with self.assertRaises(ErroPrecadastro) as cm:
            rodar_plan(S.maquina(serial="NAO-CADASTRADA"), "precadastro", pre="serial,perfil\nA-1,escola\n")
        self.assertEqual(cm.exception.codigo, "serie_ausente")


if __name__ == "__main__":
    unittest.main()
