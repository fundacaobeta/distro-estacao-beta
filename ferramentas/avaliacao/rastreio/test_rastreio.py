"""Testes do módulo rastreio. Fixtures em diretório temporário; nada do repositório real é lido.

CA2 laboratorio/avaliacao-de-qualidade: relatório por spec, CA sem teste nem [humano] aparece como descoberto.
CA5 laboratorio/avaliacao-de-qualidade: trocar um número citado sem atualizar o resultado faz a checagem falhar.
CA6 laboratorio/avaliacao-de-qualidade: entrada com mais de 90 dias gera aviso com o nome do componente.
"""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
import evidencias  # noqa: E402
import rastreio  # noqa: E402


def escrever(raiz: Path, rel: str, texto: str):
    p = raiz / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(texto, encoding="utf-8")
    return p


def executar(script: str, *args):
    return subprocess.run([sys.executable, str(AQUI / script), *args], capture_output=True, text=True)


SPEC = """# Spec
## 3. Requisitos
- **R1. Primeiro.** texto
- R2. Segundo sem negrito.
## 4. Critérios de aceite
- **CA1 (R1).** Coberto por teste automático.
- **CA2 (R1, R2).** Só roda em contêiner.
- **CA3 (R2).** Exige pessoa. [humano]
- CA4 (R2). Sem negrito e sem teste.
- **CA5.** Marcado como humano pela tarefa.
- **CA6 (R1)** Sem ponto e sem teste.
"""

TASKS = """# Tarefas
Legenda: `[humano]` exige pessoa.
- [ ] T1 Fazer o CA5 em bancada. [humano]
- [ ] T2 Outra coisa do CA6.
"""


class TestRastreio(unittest.TestCase):
    def setUp(self):
        self._t = tempfile.TemporaryDirectory()
        self.addCleanup(self._t.cleanup)
        self.raiz = Path(self._t.name)
        escrever(self.raiz, "docs/specs/dom/feat/spec.md", SPEC)
        escrever(self.raiz, "docs/specs/dom/feat/tasks.md", TASKS)
        escrever(self.raiz, "docs/specs/dom/vazia/spec.md", "# Spec sem critérios\n- **R1. Algo.** x\n")
        escrever(self.raiz, "app/tests/test_a.py", "# CA1 dom/feat\ndef test_a():\n    pass\n")
        escrever(self.raiz, "app/testar.sh",
                 "#!/bin/sh\n# CA2 dom/feat\nif [ \"${BETA_COM_DOCKER:-0}\" = 1 ]; then\n  true\nfi\n"
                 "# CA3, CA9 dom/feat\n# CA1 outro/inexistente\n")
        escrever(self.raiz, ".venv/lib/test_b.py", "# CA4 dom/feat\n")  # ignorado

    # CA2 laboratorio/avaliacao-de-qualidade
    def test_classificacao_e_descobertos(self):
        r = rastreio.gerar(self.raiz)
        cas = {c["ca"]: c for c in r["specs"]["dom/feat"]["cas"]}
        self.assertEqual({k: v["estado"] for k, v in cas.items()}, {
            "CA1": "automatico",
            "CA2": "conteiner",       # BETA_COM_DOCKER na janela seguinte à marca
            "CA3": "automatico",      # tem teste e a spec também marca [humano]
            "CA4": "descoberto",      # a marca de .venv não conta
            "CA5": "humano",          # [humano] vem da tarefa
            "CA6": "descoberto",
        })
        self.assertTrue(cas["CA3"]["parte_humana"])
        self.assertEqual(r["specs"]["dom/feat"]["automatico"], 2)
        self.assertEqual(r["specs"]["dom/feat"]["descoberto"], 2)

    def test_relatorio_lista_todas_as_specs_e_avisa_marca_orfa(self):
        r = rastreio.gerar(self.raiz)
        self.assertEqual(set(r["specs"]), {"dom/feat", "dom/vazia"})
        self.assertEqual(r["specs"]["dom/vazia"]["total_ca"], 0)
        self.assertEqual(r["specs"]["dom/vazia"]["total_r"], 1)
        self.assertEqual(r["specs"]["dom/feat"]["total_r"], 2)  # R com e sem negrito
        self.assertTrue(any("CA9" in a for a in r["avisos"]), r["avisos"])
        self.assertFalse(any("outro/inexistente" in a for a in r["avisos"]))  # spec desconhecida é ignorada

    def test_cli_grava_json_e_nao_bloqueia(self):
        saida = self.raiz / "saida" / "rastreio.json"
        p = executar("rastreio.py", "--raiz", str(self.raiz), "--saida", str(saida), "--quieto")
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertEqual(json.loads(saida.read_text())["totais"]["descoberto"], 2)


class TestEvidencias(unittest.TestCase):
    def setUp(self):
        self._t = tempfile.TemporaryDirectory()
        self.addCleanup(self._t.cleanup)
        self.raiz = Path(self._t.name)
        linhas = [{"s": "xfce", "rep": 1, "kib": 163840}, {"s": "xfce", "rep": 2, "kib": 163840},
                  {"s": "mate", "rep": 1, "kib": 145408}]
        escrever(self.raiz, "res/de.jsonl", "\n".join(json.dumps(x) for x in linhas) + "\n")
        escrever(self.raiz, "res/cfg.json", json.dumps({"a": {"b": [10, 20]}, "ok": 99, "total": 200}))
        escrever(self.raiz, "res/perf.txt", "ruido\n  Queries per second:   48327.03\nfim\n")
        self.res_json = self.raiz / "ferramentas/avaliacao/saida/evidencias.json"

    def doc(self, texto, nome="docs/x.md"):
        escrever(self.raiz, nome, texto)

    def rodar(self):
        return executar("evidencias.py", "--raiz", str(self.raiz), "--saida", str(self.res_json), "--quieto")

    # CA5 laboratorio/avaliacao-de-qualidade
    def test_numeros_que_batem_passam(self):
        self.doc("\n".join([
            "Xfce usa 160 MiB <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=160 -->.",
            "MATE 142 MiB <!-- evidencia: res/de.jsonl [s=mate,rep=1].kib/1024=142 -->.",
            "Segundo valor 20 <!-- evidencia: res/cfg.json a.b[1]=20 -->.",
            "Soma 30 <!-- evidencia: res/cfg.json soma(a.b)=30 -->.",
            "Taxa 49,5% <!-- evidencia: res/cfg.json 100*ok/total=49.5 -->.",
            "Cerca de 48 mil <!-- evidencia: res/perf.txt re:/Queries per second:\\s+([\\d.]+)//1000=48~1 -->.",
            "Faixa <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=159..161 -->.",
            "Relativa <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=155~5% -->.",
            "Contagem <!-- evidencia: res/de.jsonl n([s=xfce])=2 -->.",
            "Filtro <!-- evidencia: res/de.jsonl n([kib>=163000,s=xfce])=2 -->.",
        ]))
        p = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        t = json.loads(self.res_json.read_text())["totais"]
        self.assertEqual((t["marcas"], t["ok"], t["diverge"], t["erro"]), (10, 10, 0, 0))

    # CA5 laboratorio/avaliacao-de-qualidade
    def test_trocar_o_numero_do_texto_faz_a_checagem_falhar(self):
        self.doc("Xfce usa 160 MiB <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=160 -->.\n")
        self.assertEqual(self.rodar().returncode, 0)
        self.doc("Xfce usa 190 MiB <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=190 -->.\n")
        p = executar("evidencias.py", "--raiz", str(self.raiz), "--saida", str(self.res_json))
        self.assertEqual(p.returncode, 1)
        self.assertIn("DIVERGE", p.stdout)
        self.assertIn("docs/x.md:1", p.stdout)
        self.assertIn("160", p.stdout)  # mostra o calculado ao lado do texto
        m = json.loads(self.res_json.read_text())["marcas"][0]
        self.assertEqual(m["situacao"], "diverge")

    # CA5 laboratorio/avaliacao-de-qualidade
    def test_trocar_o_resultado_sem_atualizar_o_texto_tambem_falha(self):
        self.doc("Xfce 160 <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=160 -->\n")
        self.assertEqual(self.rodar().returncode, 0)
        escrever(self.raiz, "res/de.jsonl", json.dumps({"s": "xfce", "rep": 1, "kib": 300000}) + "\n")
        self.assertEqual(self.rodar().returncode, 1)

    def test_erros_sao_reportados(self):
        casos = {
            "arquivo ausente": "<!-- evidencia: res/nao-existe.jsonl n([*])=1 -->",
            "campo inexistente": "<!-- evidencia: res/de.jsonl media([s=xfce].zzz)=1 -->",
            "filtro sem linhas": "<!-- evidencia: res/de.jsonl media([s=nenhum].kib)=1 -->",
            "regex sem resultado": "<!-- evidencia: res/perf.txt re:/nada aqui (\\d+)/=1 -->",
            "sem valor": "<!-- evidencia: res/de.jsonl n([*]) -->",
            "caminho fora do repositório": "<!-- evidencia: ../fora.json n([*])=1 -->",
            "expressão proibida": "<!-- evidencia: res/de.jsonl __import__('os')=1 -->",
        }
        for nome, marca in casos.items():
            with self.subTest(nome):
                self.doc(f"Texto {marca}\n")
                p = self.rodar()
                self.assertEqual(p.returncode, 1, nome)
                self.assertEqual(json.loads(self.res_json.read_text())["marcas"][0]["situacao"], "erro", nome)

    def test_marca_em_codigo_e_ignorada(self):
        self.doc("Exemplo: `<!-- evidencia: res/x.json a=1 -->`\n\n```\n<!-- evidencia: res/y.json b=2 -->\n```\n")
        self.assertEqual(self.rodar().returncode, 0)
        self.assertEqual(json.loads(self.res_json.read_text())["totais"]["marcas"], 0)

    def test_numeros_sem_evidencia_sao_listados(self):
        self.doc("Xfce 160 <!-- evidencia: res/de.jsonl media([s=xfce].kib)/1024=160 -->\nOutro 55 ms\n")
        escrever(self.raiz, "ferramentas/avaliacao/rastreio/numeros.yaml", """numeros:
  - {id: ram-xfce, descricao: RAM Xfce, arquivo: docs/x.md, trecho: Xfce 160, situacao: marcado}
  - {id: sem-marca, descricao: Outro, arquivo: docs/x.md, trecho: Outro 55 ms, situacao: marcado}
  - {id: tempo, descricao: Tempo, arquivo: docs/x.md, trecho: Outro 55 ms, situacao: sem, motivo: sem arquivo}
  - {id: sumiu, descricao: Sumiu, arquivo: docs/x.md, trecho: nao esta, situacao: marcado}
  - {id: futuro, descricao: Ainda nao citado, situacao: sem, motivo: nada versionado}
""")
        self.assertEqual(self.rodar().returncode, 0)
        n = {x["id"]: x["situacao"] for x in json.loads(self.res_json.read_text())["numeros"]}
        self.assertEqual(n, {"ram-xfce": "ok", "sem-marca": "falta_marca", "tempo": "sem_evidencia",
                             "sumiu": "citacao_nao_encontrada", "futuro": "sem_evidencia"})


class TestValidade(unittest.TestCase):
    YAML = """componentes:
  velho:
    nome: Componente Velho
    data: "2026-08-01"
  limite:
    nome: No Limite
    data: "2026-10-03"
  novo:
    nome: Componente Novo
    data: "2026-12-01"
  semdata:
    nome: Sem Data
    data: nao_verificado
"""

    def setUp(self):
        self._t = tempfile.TemporaryDirectory()
        self.addCleanup(self._t.cleanup)
        self.raiz = Path(self._t.name)
        escrever(self.raiz, "pesquisa/componentes/licencas.yaml", self.YAML)

    def rodar(self, *extra):
        return executar("validade.py", "--raiz", str(self.raiz), "--hoje", "2027-01-01", *extra)

    # CA6 laboratorio/avaliacao-de-qualidade
    def test_mais_de_90_dias_gera_aviso_com_o_nome(self):
        p = self.rodar()
        self.assertEqual(p.returncode, 0, p.stderr)  # aviso não bloqueia
        self.assertIn("AVISO: Componente Velho (velho)", p.stdout)
        self.assertNotIn("Componente Novo", p.stdout.replace("validade:", ""))
        # 2026-10-03 até 2027-01-01 = 90 dias: ainda dentro do limite
        self.assertNotIn("No Limite", p.stdout)
        res = json.loads((self.raiz / "ferramentas/avaliacao/saida/validade.json").read_text())
        self.assertEqual([v["componente"] for v in res["vencidas"]][:1], ["velho"])
        self.assertEqual(res["vencidas"][0]["idade_dias"], 153)

    # CA6 laboratorio/avaliacao-de-qualidade
    def test_um_dia_acima_do_limite_vence(self):
        p = executar("validade.py", "--raiz", str(self.raiz), "--hoje", "2027-01-02")
        self.assertIn("No Limite", p.stdout)

    # CA6 laboratorio/avaliacao-de-qualidade
    def test_sem_data_usa_a_data_do_arquivo_e_diz_isso(self):
        p = self.rodar()
        res = json.loads((self.raiz / "ferramentas/avaliacao/saida/validade.json").read_text())
        sem = next(e for e in res["entradas"] if e["componente"] == "semdata")
        self.assertIn("porque o componente não tem data de verificação", sem["origem_da_data"])
        self.assertEqual(res["totais"]["sem_data_de_verificacao"], 1)
        self.assertIn("1 sem data", p.stdout)

    def test_estrito_falha_quando_ha_vencida(self):
        self.assertEqual(self.rodar("--estrito").returncode, 1)


if __name__ == "__main__":
    unittest.main()
