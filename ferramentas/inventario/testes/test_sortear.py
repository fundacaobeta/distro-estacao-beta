import contextlib
import csv
import io
import json
import os
import shutil
import tempfile
import unittest
from collections import Counter

import _comum as c
import beta_inv as bi
import sortear_ondas as so


def rodar(entrada, saida, *extra):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        rc = so.main([entrada, "--saida", saida] + list(extra))
    return rc, out.getvalue(), err.getvalue()


def ler_ondas(saida):
    ondas = []
    i = 1
    while os.path.exists(os.path.join(saida, "onda-%02d.csv" % i)):
        with open(os.path.join(saida, "onda-%02d.csv" % i), encoding="utf-8", newline="") as f:
            ondas.append(list(csv.DictReader(f)))
        i += 1
    return ondas


class TestAlocar(unittest.TestCase):
    def test_soma_igual_ao_tamanho_e_respeita_capacidade(self):
        aloc = so.alocar(10, {"a": 3, "b": 100, "c": 100}, {})
        self.assertEqual(sum(aloc.values()), 10)
        self.assertLessEqual(aloc["a"], 3)

    def test_minimo_e_excecao_de_estrato_pequeno(self):
        aloc = so.alocar(10, {"a": 1, "b": 500, "c": 500}, {"a": 2, "b": 2, "c": 2})
        self.assertEqual(aloc["a"], 1)  # so tem 1: entra inteiro
        self.assertGreaterEqual(aloc["b"], 2)

    def test_minimo_maior_que_onda_falha(self):
        with self.assertRaises(ValueError):
            so.alocar(2, {"a": 5, "b": 5, "c": 5}, {"a": 1, "b": 1, "c": 1})

    def test_parse_ondas(self):
        self.assertEqual(so.parse_ondas("50,250,1000,resto"), [50, 250, 1000, "resto"])
        with self.assertRaises(ValueError):
            so.parse_ondas("resto,10")
        with self.assertRaises(ValueError):
            so.parse_ondas("0,10")


class TestSortear(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.entrada, cls.maquinas = c.dataset()
        cls.saida = tempfile.mkdtemp(prefix="beta-inv-sort-")
        cls.rc, cls.out, cls.err = rodar(cls.entrada, cls.saida, "--semente", "beta-teste-1")
        cls.ondas = ler_ondas(cls.saida)
        with open(os.path.join(cls.saida, "plano.json"), encoding="utf-8") as f:
            cls.plano = json.load(f)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.saida, ignore_errors=True)

    def test_tamanhos_das_ondas(self):
        self.assertEqual(self.rc, 0, self.err)
        self.assertEqual([len(o) for o in self.ondas], [50, 250, 1000, 5700])

    def test_ondas_disjuntas_e_cobrem_o_parque(self):
        ids = [l["id_maquina"] for o in self.ondas for l in o]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertEqual(set(ids), {m["id_maquina"] for m in self.maquinas})

    def test_onda1_cobre_todos_os_estratos(self):
        estratos = set(self.plano["estratos"])
        na_onda1 = {l["estrato"] for l in self.ondas[0]}
        self.assertEqual(estratos - na_onda1, set(self.plano["estratos_abaixo_do_minimo"]) & (estratos - na_onda1))
        self.assertEqual(self.plano["estratos_sem_maquina_na_onda_1"], [])
        self.assertEqual(na_onda1, estratos)

    def test_estratos_batem_com_atributos_dos_inventarios(self):
        regras = bi.carregar_regras()
        attrs = {m["id_maquina"]: bi.atributos({k: v for k, v in m.items() if not k.startswith("_")}, regras)
                 for m in self.maquinas}
        for l in self.ondas[1][:100]:
            a = attrs[l["id_maquina"]]
            esperado = "ram=%s/cpu=%s/disco=%s/firmware=%s" % (a["ram_estrato"], a["cpu_estrato"], a["disco_estrato"], a["firmware_estrato"])
            self.assertEqual(l["estrato"], esperado)

    def test_proporcionalidade_da_onda_grande(self):
        # a onda 3 (1000 de ~6700 restantes) deve ficar perto da proporcao do estrato
        pop = self.plano["estratos"]
        c1 = Counter(l["estrato"] for l in self.ondas[0])
        c2 = Counter(l["estrato"] for l in self.ondas[1])
        c3 = Counter(l["estrato"] for l in self.ondas[2])
        restante_antes = {e: pop[e] - c1[e] - c2[e] for e in pop}
        tot = sum(restante_antes.values())
        for e, n in c3.items():
            esperado = 1000 * restante_antes[e] / tot
            self.assertLessEqual(abs(n - esperado), 2.0, e)

    def test_reproduzivel_com_mesma_semente_e_difere_com_outra(self):
        outra = tempfile.mkdtemp(prefix="beta-inv-sort-")
        try:
            rodar(self.entrada, outra, "--semente", "beta-teste-1")
            igual = [[l["id_maquina"] for l in o] for o in ler_ondas(outra)]
            self.assertEqual(igual, [[l["id_maquina"] for l in o] for o in self.ondas])
            rodar(self.entrada, outra, "--semente", "beta-teste-2")
            dif = ler_ondas(outra)[0]
            self.assertNotEqual([l["id_maquina"] for l in dif], [l["id_maquina"] for l in self.ondas[0]])
        finally:
            shutil.rmtree(outra, ignore_errors=True)

    def test_plano_registra_semente_digest_e_ondas(self):
        p = self.plano
        self.assertEqual(p["semente"], "beta-teste-1")
        self.assertEqual(len(p["digest_inventario_sha256"]), 64)
        self.assertEqual([o["tamanho"] for o in p["ondas"]], [50, 250, 1000, 5700])
        self.assertEqual(sum(sum(o["por_estrato"].values()) for o in p["ondas"]), 7000)
        self.assertIn("criterio_parada", p)

    def test_cobertura_md(self):
        with open(os.path.join(self.saida, "cobertura.md"), encoding="utf-8") as f:
            txt = f.read()
        self.assertIn("beta-teste-1", txt)
        self.assertIn("Onda 4", txt)
        self.assertIn("pelo menos uma maquina na onda 1", txt)

    def test_csv_sem_dados_pessoais(self):
        cab = set(self.ondas[0][0].keys())
        self.assertTrue(cab.isdisjoint({"serial", "mac", "hostname", "usuario"}))

    def test_dimensoes_parametrizaveis(self):
        s = tempfile.mkdtemp(prefix="beta-inv-sort-")
        try:
            rc, _, _ = rodar(self.entrada, s, "--semente", "x", "--dimensoes", "ram,cpu", "--ondas", "20,100,resto")
            self.assertEqual(rc, 0)
            with open(os.path.join(s, "plano.json"), encoding="utf-8") as f:
                p = json.load(f)
            self.assertEqual(p["dimensoes"], ["ram", "cpu"])
            self.assertLessEqual(len(p["estratos"]), 12)  # 4 faixas de RAM x 4 de CPU, no maximo
            self.assertEqual([o["tamanho"] for o in p["ondas"]], [20, 100, 6880])
        finally:
            shutil.rmtree(s, ignore_errors=True)

    def test_erros_de_uso(self):
        s = tempfile.mkdtemp(prefix="beta-inv-sort-")
        try:
            self.assertEqual(rodar(self.entrada, s, "--semente", "x", "--dimensoes", "cor")[0], 2)
            self.assertEqual(rodar(self.entrada, s, "--semente", "x", "--ondas", "resto,5")[0], 2)
            # onda 1 menor que o numero de estratos: falha em vez de deixar estrato sem maquina
            rc, _, err = rodar(self.entrada, s, "--semente", "x", "--ondas", "5,resto")
            self.assertEqual(rc, 1)
            self.assertIn("minimo", err)
        finally:
            shutil.rmtree(s, ignore_errors=True)

    def test_estrato_menor_que_o_minimo_e_declarado(self):
        s = tempfile.mkdtemp(prefix="beta-inv-sort-")
        try:
            rc, _, _ = rodar(self.entrada, s, "--semente", "x", "--ondas", "400,resto", "--minimo-primeira-onda", "3")
            self.assertEqual(rc, 0)
            with open(os.path.join(s, "plano.json"), encoding="utf-8") as f:
                p = json.load(f)
            pequenos = sorted(e for e, n in p["estratos"].items() if n < 3)
            self.assertTrue(pequenos)
            self.assertEqual(p["estratos_abaixo_do_minimo"], pequenos)
            self.assertEqual(p["estratos_sem_maquina_na_onda_1"], [])
            o1 = p["ondas"][0]["por_estrato"]
            for e, n in p["estratos"].items():
                self.assertGreaterEqual(o1.get(e, 0), min(3, n))
        finally:
            shutil.rmtree(s, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
