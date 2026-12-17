"""Os tres tenants de exemplo publicados (porte P, M e G) passam no validador, compoem e geram pacote."""
import datetime as dt
import re
import tempfile
import unittest
from pathlib import Path

import _util
import compor
import gerar_pacote as gp
import validar

TENANTS = {"P": "exemplo-p", "M": "exemplo-m", "G": "exemplo-g"}
HOJE = dt.date(2026, 1, 15)
DATA = "2026-01-15T12:00:00Z"
CPF = re.compile(r"\b\d{3}\.?\d{3}\.?\d{3}-?\d{2}\b")
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")
# Chaves cujo valor seria segredo: so podem ser referencia sops://.
SEGREDO = re.compile(r"(senha|password|token|secret|segredo|segredo_ref|credencial|chave)", re.I)


def dir_tenant(porte):
    return _util.CONFIG / "tenants" / TENANTS[porte]


def arquivos_texto(raiz):
    return sorted(p for p in raiz.rglob("*") if p.is_file())


class TenantsDeExemplo(unittest.TestCase):
    # CA1 gestao/configuracao-como-codigo
    # Os tres tenants de exemplo (porte P, M e G) estao publicados em `config/tenants/`, cada um valido no
    # `validar.py`, composto pelo `compor.py` com `nucleo.lock` em dia e com pacote gerado pelo `gerar_pacote.py`
    # (mesma entrada, mesmos bytes). Os cinco tenants invalidos com mensagem em portugues estao em
    # `test_criterios.py` (TestEsquemaPublicadoComExemplos).
    def test_os_tres_portes_validam_compoem_e_geram_pacote_reprodutivel(self):
        for porte in TENANTS:
            with self.subTest(porte):
                raiz = dir_tenant(porte)
                self.assertTrue(raiz.is_dir(), f"falta {raiz}")
                rel, _ = validar.validar_tenant(raiz, _util.NUCLEO, hoje=HOJE)
                self.assertEqual(rel.erros, [])
                comp = compor.compor_tenant(raiz, _util.NUCLEO)
                self.assertEqual(comp.orgao["porte"], porte)
                lock = compor.carregar_yaml(raiz / "nucleo.lock")
                self.assertEqual(lock["sha256"], compor.hash_nucleo(_util.NUCLEO))
                self.assertEqual(lock["versao"], compor.versao_nucleo(_util.NUCLEO))
                with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
                    r1 = gp.gerar(raiz, _util.NUCLEO, Path(a) / "s", data_emissao=DATA)
                    r2 = gp.gerar(raiz, _util.NUCLEO, Path(b) / "s", data_emissao=DATA)
                    self.assertEqual(Path(r1["_saida"]).read_bytes(), Path(r2["_saida"]).read_bytes())
                    self.assertEqual(gp.verificar(Path(r1["_saida"]))["tenant"], comp.orgao["orgao"])

    def test_cada_tenant_reflete_o_seu_porte(self):
        docs = {p: compor.carregar_yaml(dir_tenant(p) / "tenant.yaml") for p in TENANTS}
        self.assertEqual({p: d["porte"] for p, d in docs.items()}, {p: p for p in TENANTS})
        replicas = {p: d["identidade"]["maquina"]["replicas"] for p, d in docs.items()}
        self.assertEqual(replicas["P"], 1)
        self.assertGreaterEqual(replicas["M"], 2)
        self.assertGreaterEqual(replicas["G"], replicas["M"])
        self.assertTrue(docs["P"]["backup"]["habilitado"])
        # P: sem TI no orgao (nenhum grupo beta-ti), poucas secretarias e poucas maquinas, so edicoes Lite e Comum.
        self.assertNotIn("beta-ti", docs["P"]["identidade"]["mapeamento_grupos"])
        self.assertLess(len(docs["P"]["secretarias"]), len(docs["M"]["secretarias"]))
        self.assertLess(len(docs["M"]["secretarias"]), len(docs["G"]["secretarias"]))
        n = {p: len(compor.carregar_yaml(dir_tenant(p) / "maquinas/inventario.yaml")["maquinas"]) for p in TENANTS}
        self.assertLessEqual(n["P"], 15)
        self.assertLess(n["P"], n["M"])
        self.assertLess(n["M"], n["G"])
        # RPO e RTO por porte (servicos-de-base/plan.md): P 24 h e 2 dias; M 4 h e 8 h; G mais curto que M.
        bk = {p: d["servicos_base"]["backup"] for p, d in docs.items()}
        self.assertEqual((bk["P"]["rpo_horas"], bk["P"]["rto_horas"]), (24, 48))
        self.assertEqual((bk["M"]["rpo_horas"], bk["M"]["rto_horas"]), (4, 8))
        self.assertLess(bk["G"]["rpo_horas"], bk["M"]["rpo_horas"])
        self.assertLess(bk["G"]["rto_horas"], bk["M"]["rto_horas"])
        # M e G acrescentam copia imutavel (terceiro destino).
        self.assertEqual(len(bk["P"]["destinos"]), 2)
        self.assertGreaterEqual(len(bk["M"]["destinos"]), 3)
        self.assertGreaterEqual(len(bk["G"]["destinos"]), 3)

    def test_sao_ficticios_sem_cpf_email_nem_segredo_em_texto_claro(self):
        for porte in TENANTS:
            for arq in arquivos_texto(dir_tenant(porte)):
                texto = arq.read_text(encoding="utf-8")
                rel = arq.relative_to(_util.CONFIG)
                with self.subTest(str(rel)):
                    self.assertIsNone(CPF.search(texto), "parece CPF")
                    self.assertIsNone(EMAIL.search(texto), "parece e-mail")
                    for n, linha in enumerate(texto.splitlines(), 1):
                        sem_comentario = linha.split("#", 1)[0]
                        m = re.match(r"\s*-?\s*([\w]*)\s*:\s*(.+)$", sem_comentario)
                        if m and SEGREDO.fullmatch(m.group(1)):
                            self.assertRegex(m.group(2).strip().strip("'\""), r"^sops://", f"linha {n}: {linha.strip()}")
                    if arq.name == "tenant.yaml":
                        self.assertIn("nao existem", texto)
        # O tenant de cada porte nao repete o orgao, o IBGE nem o dominio dos outros.
        docs = [compor.carregar_yaml(dir_tenant(p) / "tenant.yaml") for p in TENANTS]
        for chave in ("orgao", "ibge", "dominio"):
            self.assertEqual(len({d[chave] for d in docs}), 3, chave)
        # Nenhum dos tres usa o orgao ou o dominio real do exemplo de homologacao.
        betim = compor.carregar_yaml(_util.EXEMPLO / "tenant.yaml")
        for d in docs:
            self.assertNotEqual(d["orgao"], betim["orgao"])
            self.assertNotEqual(d["ibge"], betim["ibge"])


if __name__ == "__main__":
    unittest.main()
