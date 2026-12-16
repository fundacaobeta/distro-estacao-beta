import contextlib
import csv
import io
import json
import os
import shutil
import tempfile
import unittest

import _comum as c
import beta_inv as bi
import consolidar


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        return f.read()


def rodar(entrada, saida, *extra):
    with contextlib.redirect_stdout(io.StringIO()):
        return consolidar.main([entrada, "--saida", saida] + list(extra))


class TestDerivados(unittest.TestCase):
    def test_ram_nominal_tolera_reserva_de_video(self):
        self.assertEqual(bi.ram_nominal_gb(3700, 0.85), 4)   # 4 GB com iGPU
        self.assertEqual(bi.ram_nominal_gb(1900, 0.85), 2)
        self.assertEqual(bi.ram_nominal_gb(7800, 0.85), 8)
        self.assertEqual(bi.ram_nominal_gb(2900, 0.85), 3)   # 3 GB de verdade
        self.assertIsNone(bi.ram_nominal_gb(None, 0.85))

    def test_faixas_de_ram(self):
        cortes = [4, 8]
        self.assertEqual(bi.ram_faixa(3, cortes), "<4 GB")
        self.assertEqual(bi.ram_faixa(4, cortes), "4-8 GB")
        self.assertEqual(bi.ram_faixa(8, cortes), "4-8 GB")
        self.assertEqual(bi.ram_faixa(12, cortes), ">8 GB")

    def test_edicao_regra_parametrizavel(self):
        r = bi.carregar_regras()
        base = {"ram_nominal_gb": 4, "cpu_nivel": 2, "disco_tipo": "hdd"}
        self.assertEqual(bi.edicao_sugerida(base, r), "Comum")
        self.assertEqual(bi.edicao_sugerida(dict(base, ram_nominal_gb=2), r), "Lite")
        self.assertEqual(bi.edicao_sugerida(dict(base, ram_nominal_gb=1), r), "Nao_suportada")
        self.assertEqual(bi.edicao_sugerida(dict(base, cpu_nivel=0), r), "Nao_suportada")
        self.assertEqual(bi.edicao_sugerida(dict(base, cpu_nivel=None), r), "Indefinida")
        r2 = bi.copia(r)
        r2["edicoes"]["comum_exige_ssd"] = True
        self.assertEqual(bi.edicao_sugerida(base, r2), "Lite")
        r2["edicoes"]["ram_min_comum_gb"] = 8
        self.assertEqual(bi.edicao_sugerida(dict(base, ram_nominal_gb=6, disco_tipo="ssd"), r2), "Lite")


class TestConsolidar(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.entrada, cls.maquinas = c.dataset()
        cls.saida = tempfile.mkdtemp(prefix="beta-inv-cons-")
        assert rodar(cls.entrada, cls.saida) == 0
        with open(os.path.join(cls.saida, "resumo.json"), encoding="utf-8") as f:
            cls.resumo = json.load(f)
        with open(os.path.join(cls.saida, "maquinas.csv"), encoding="utf-8", newline="") as f:
            cls.linhas = list(csv.DictReader(f))

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.saida, ignore_errors=True)

    def test_sintetico_tem_7000_maquinas_validas(self):
        self.assertEqual(len(self.maquinas), 7000)
        self.assertEqual(self.resumo["maquinas"], 7000)
        self.assertEqual(len(self.linhas), 7000)
        self.assertEqual(self.resumo["rejeitados"], 0)

    def test_percentuais_somam_100(self):
        for chave in ("nivel_x86_64", "ram_faixa", "disco", "firmware", "tpm", "edicao_sugerida", "secure_boot"):
            soma = sum(v["pct"] for v in self.resumo[chave].values())
            self.assertAlmostEqual(soma, 100.0, delta=0.05, msg=chave)
            self.assertEqual(sum(v["n"] for v in self.resumo[chave].values()), 7000, chave)

    def test_nivel_confere_com_contagem_independente(self):
        esperado = {}
        for m in self.maquinas:
            n = m["cpu"]["nivel_x86_64"]
            esperado[n] = esperado.get(n, 0) + 1
        rot = {0: "sem 64 bits", 1: "x86-64-v1", 2: "x86-64-v2", 3: "x86-64-v3", 4: "x86-64-v4"}
        for n, q in esperado.items():
            self.assertEqual(self.resumo["nivel_x86_64"][rot[n]]["n"], q)

    def test_faixa_ram_confere_com_contagem_independente(self):
        # independente: nominal embutido no gerador nao existe; recalcula pelo limiar de 4 GB
        abaixo4 = sum(1 for m in self.maquinas if m["ram_mb"] < 4 * 1024 * 0.85)
        self.assertEqual(self.resumo["ram_faixa"]["<4 GB"]["n"], abaixo4)

    def test_decisao_base_aplicada(self):
        d = self.resumo["decisao_base"]
        uniao = sum(1 for m in self.maquinas
                    if m["cpu"]["nivel_x86_64"] < 2 or m["ram_mb"] < 4 * 1024 * 0.85)
        self.assertEqual(d["cpu_ou_ram_abaixo"]["n"], uniao)
        esperado = "a" if 100.0 * uniao / 7000 > 10 else "b"
        self.assertEqual(d["ramo"], esperado)
        self.assertEqual(d["parametros"]["limite_pct"], 10.0)

    def test_limite_configuravel_muda_o_ramo(self):
        pct = self.resumo["decisao_base"]["cpu_ou_ram_abaixo"]["pct"]
        alto = tempfile.mkdtemp(prefix="beta-inv-cons-")
        try:
            rodar(self.entrada, alto, "--limite-pct", str(pct + 1))
            with open(os.path.join(alto, "resumo.json"), encoding="utf-8") as f:
                self.assertEqual(json.load(f)["decisao_base"]["ramo"], "b")
        finally:
            shutil.rmtree(alto, ignore_errors=True)

    def test_ramos_a_e_b_em_parques_construidos(self):
        for perfil, ramo in (("antigo", "a"), ("novo", None)):
            ms = c.gerar_sinteticos.gerar(600, 7, perfil)
            attrs = [bi.atributos({k: v for k, v in m.items() if not k.startswith("_")}, bi.carregar_regras()) for m in ms]
            d = consolidar.decisao_base(attrs, bi.carregar_regras())
            if ramo:
                self.assertEqual(d["ramo"], ramo)
        # parque 100% bom -> ramo b; 11% ruim -> ramo a; exatamente 10% -> b ("mais de 10%")
        r = bi.carregar_regras()
        def parque(n_ruim, n):
            return [{"cpu_nivel": 1 if i < n_ruim else 3, "ram_nominal_gb": 8} for i in range(n)]
        self.assertEqual(consolidar.decisao_base(parque(0, 100), r)["ramo"], "b")
        self.assertEqual(consolidar.decisao_base(parque(10, 100), r)["ramo"], "b")
        self.assertEqual(consolidar.decisao_base(parque(11, 100), r)["ramo"], "a")

    def test_desconhecidos_e_robustez(self):
        r = bi.carregar_regras()
        attrs = [{"cpu_nivel": 3, "ram_nominal_gb": 8}] * 80 + [{"cpu_nivel": None, "ram_nominal_gb": None}] * 20
        d = consolidar.decisao_base(attrs, r)
        self.assertEqual(d["ramo"], "b")
        self.assertFalse(d["decisao_robusta_aos_desconhecidos"])  # pior caso 20% > 10%

    def test_csv_sem_dados_pessoais(self):
        cab = list(self.linhas[0].keys())
        for proibido in ("serial", "mac", "hostname", "usuario", "nome_impressora"):
            self.assertNotIn(proibido, cab)
        txt = ler(os.path.join(self.saida, "maquinas.csv"))
        seriais = [m["serial"] for m in self.maquinas[:200] if m["serial"]]
        macs = [m["rede"][0]["mac"] for m in self.maquinas[:200]]
        self.assertFalse([x for x in seriais + macs if x in txt])
        self.assertTrue(all(l["edicao_sugerida"] for l in self.linhas))

    def test_rejeita_arquivo_invalido_e_repete_id(self):
        d = tempfile.mkdtemp(prefix="beta-inv-rej-")
        s = tempfile.mkdtemp(prefix="beta-inv-rej-s-")
        try:
            ms = c.gerar_sinteticos.gerar(10, 3)
            c.gerar_sinteticos.gravar(ms, d)
            with open(os.path.join(d, "lixo.json"), "w") as f:
                f.write('{"esquema": "beta.inventario/v1"}')
            with open(os.path.join(d, "quebrado.json"), "w") as f:
                f.write("{nao e json")
            # repete o id de uma maquina com coleta mais antiga: deve ficar a mais nova
            velho = {k: v for k, v in ms[0].items() if not k.startswith("_")}
            velho["coletado_em"] = "2020-01-01T00:00:00Z"
            velho["ram_mb"] = 1
            with open(os.path.join(d, "copia.json"), "w") as f:
                json.dump(velho, f)
            self.assertEqual(rodar(d, s), 0)
            with open(os.path.join(s, "resumo.json"), encoding="utf-8") as f:
                r = json.load(f)
            self.assertEqual(r["maquinas"], 10)
            self.assertEqual(r["rejeitados"], 2)
            self.assertEqual(r["ids_repetidos"], 1)
            with open(os.path.join(s, "maquinas.csv"), encoding="utf-8", newline="") as fcsv:
                linha = [l for l in csv.DictReader(fcsv) if l["id_maquina"] == ms[0]["id_maquina"]][0]
            self.assertNotEqual(linha["ram_mb"], "1")
        finally:
            shutil.rmtree(d, ignore_errors=True)
            shutil.rmtree(s, ignore_errors=True)

    def test_relatorio_tem_secoes(self):
        txt = ler(os.path.join(self.saida, "relatorio.md"))
        for trecho in ("Regra de decisao da base", "Nivel x86-64", "Faixa de RAM", "Disco", "Firmware", "TPM", "Edicao sugerida"):
            self.assertIn(trecho, txt)


if __name__ == "__main__":
    unittest.main()
