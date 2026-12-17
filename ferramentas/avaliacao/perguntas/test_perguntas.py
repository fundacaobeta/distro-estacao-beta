"""Testes do módulo perguntas com fixtures próprias (sem tocar no repositório real).

CA7 (laboratorio/avaliacao-de-qualidade): golden set com 50 ou mais perguntas, fontes existentes e com o trecho.
CA7 laboratorio/avaliacao-de-qualidade: --responder e --respostas pontuam com deve_conter e nao_deve_conter.
CA8 laboratorio/avaliacao-de-qualidade: os três roteiros existem e definem o formato de saída.
R9 laboratorio/avaliacao-de-qualidade: o esquema do relatório de agente aceita o válido e recusa o inválido.
"""
import copy
import json
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import yaml

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
import perguntas as P  # noqa: E402
import validar_relatorio as V  # noqa: E402

PY = sys.executable
FONTE_ADR = "docs/adr/estacao/chromium.md"
FONTE_SPEC = "docs/specs/gestao/agente/spec.md"
TEXTO_ADR = ("# ADR\n\n- **Domínio:** estacao\n- **Status:** Aceito\n\n## Decisão\n"
             "O Chromium é o navegador   padrão.\nO Firefox ESR não é usado.\n")
TEXTO_SPEC = "# Spec\n\n- **R1.** A fila padrão é 50 MB.\n"


def pergunta(i, **kw):
    p = {
        "id": f"Q{i:03d}", "dominio": "estacao", "tipo": "decisao", "status_fonte": "Aceito",
        "pergunta": f"Qual o navegador {i}?",
        "resposta_esperada": "O Chromium. O Firefox ESR não é usado.",
        "deve_conter": ["Chromium"], "nao_deve_conter": [r"(?<!não )(usa|adota) o Firefox"],
        "fonte": {"arquivo": FONTE_ADR, "trecho": "O Chromium é o navegador padrão."},
    }
    p.update(kw)
    return p


def conjunto(n=50):
    """n perguntas que cobrem os 10 domínios sobre as fontes da fixture."""
    doms = sorted(P.DOMINIOS)
    return [pergunta(i, dominio=doms[i % len(doms)]) for i in range(1, n + 1)]


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="perguntas-test-"))
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)
        self.raiz = self.tmp / "repo"
        for rel, txt in ((FONTE_ADR, TEXTO_ADR), (FONTE_SPEC, TEXTO_SPEC)):
            f = self.raiz / rel
            f.parent.mkdir(parents=True)
            f.write_text(txt, encoding="utf-8")
        self.saida = self.tmp / "saida"

    def yaml(self, itens, nome="p.yaml"):
        f = self.tmp / nome
        f.write_text(yaml.safe_dump(itens, allow_unicode=True), encoding="utf-8")
        return f

    def cli(self, itens, *extra):
        f = self.yaml(itens)
        cmd = [PY, str(AQUI / "perguntas.py"), "--perguntas", str(f), "--raiz", str(self.raiz),
               "--saida", str(self.saida), *extra]
        return subprocess.run(cmd, capture_output=True, text=True)

    def script(self, nome, corpo):
        f = self.tmp / nome
        f.write_text(corpo, encoding="utf-8")
        f.chmod(f.stat().st_mode | stat.S_IXUSR)
        return str(f)


class Checagem(Base):
    def test_conjunto_valido_passa_e_grava_json(self):
        r = self.cli(conjunto())
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        j = json.loads((self.saida / "perguntas.json").read_text())
        self.assertTrue(j["ok"])
        self.assertEqual(j["perguntas"], 50)

    def test_menos_de_50_falha(self):
        r = self.cli(conjunto(49))
        self.assertEqual(r.returncode, 1)
        self.assertIn("mínimo é 50", r.stdout)

    def test_fonte_inexistente(self):
        itens = conjunto()
        itens[3]["fonte"]["arquivo"] = "docs/adr/estacao/nao-existe.md"
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("fonte não existe", r.stdout)

    def test_trecho_que_sumiu_da_fonte(self):
        itens = conjunto()
        itens[0]["fonte"]["trecho"] = "O Firefox ESR é o navegador padrão."
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("trecho não encontrado", r.stdout)

    def test_trecho_ignora_diferenca_de_espacos(self):
        # a fonte tem espaços repetidos: "navegador   padrão"
        self.assertEqual(self.cli(conjunto()).returncode, 0)

    def test_id_repetido(self):
        itens = conjunto()
        itens[5]["id"] = itens[4]["id"]
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("id repetido", r.stdout)

    def test_regex_invalida(self):
        itens = conjunto()
        itens[1]["deve_conter"] = ["(abre"]
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("regex inválida", r.stdout)

    def test_status_da_adr_diverge(self):
        itens = conjunto()
        itens[2]["status_fonte"] = "Proposto"
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("não consta no Status da ADR", r.stdout)

    def test_resposta_esperada_incoerente(self):
        itens = conjunto()
        itens[0]["resposta_esperada"] = "O Firefox ESR."
        r = self.cli(itens)
        self.assertEqual(r.returncode, 1)
        self.assertIn("resposta_esperada incoerente", r.stdout)

    def test_tipo_invalido_e_dominio_sem_pergunta(self):
        itens = conjunto()
        itens[0]["tipo"] = "opiniao"
        self.assertIn("tipo inválido", self.cli(itens).stdout)
        so_estacao = [pergunta(i) for i in range(1, 51)]
        r = self.cli(so_estacao)
        self.assertIn("domínio sem pergunta: produto", r.stdout)

    def test_fonte_absoluta_ou_fora_da_raiz_e_recusada(self):
        itens = conjunto()
        itens[0]["fonte"]["arquivo"] = "/etc/hosts"
        itens[1]["fonte"]["arquivo"] = "../fora.md"
        r = self.cli(itens)
        self.assertEqual(r.stdout.count("fonte deve ser caminho relativo"), 2)

    def test_arquivo_de_perguntas_que_nao_e_lista(self):
        f = self.tmp / "x.yaml"
        f.write_text("a: 1\n")
        r = subprocess.run([PY, str(AQUI / "perguntas.py"), "--perguntas", str(f), "--saida", str(self.saida)],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 2)


class Pontuacao(Base):
    def oraculo(self, itens):
        """Comando que responde certo: devolve a resposta_esperada da pergunta lida no stdin."""
        mapa = {p["pergunta"]: p["resposta_esperada"] for p in itens}
        arq = self.tmp / "mapa.json"
        arq.write_text(json.dumps(mapa, ensure_ascii=False))
        return self.script("certo.py", (
            f"#!{PY}\nimport json,sys\nm=json.load(open({str(arq)!r}))\n"
            "print(m.get(sys.stdin.read(),''))\n"))

    def errado(self):
        return self.script("errado.py", (
            f"#!{PY}\nimport sys\nsys.stdin.read()\n"
            "print('A prefeitura usa o Firefox ESR com LibreOffice.')\n"))

    def nota(self):
        return json.loads((self.saida / "perguntas-nota.json").read_text())

    def test_responder_certo_tem_nota_maxima(self):
        itens = conjunto()
        r = self.cli(itens, "--responder", self.oraculo(itens))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        n = self.nota()
        self.assertEqual((n["total"], n["acertos"], n["nota"]), (50, 50, 1.0))
        self.assertEqual(n["falhas"], [])

    def test_responder_errado_tem_nota_zero_e_lista_falhas(self):
        itens = conjunto()
        r = self.cli(itens, "--responder", self.errado(), "--minimo", "0.5")
        self.assertEqual(r.returncode, 1)
        n = self.nota()
        self.assertEqual(n["acertos"], 0)
        self.assertEqual(len(n["falhas"]), 50)
        tipos = {f["tipo"] for f in n["falhas"][0]["falhas"]}
        self.assertEqual(tipos, {"faltou", "proibido"})

    def test_proibido_derruba_resposta_que_tem_o_termo_certo(self):
        itens = conjunto()
        cmd = self.script("misto.py", (
            f"#!{PY}\nimport sys\nsys.stdin.read()\n"
            "print('O Chromium é padrão, mas a prefeitura usa o Firefox.')\n"))
        self.cli(itens, "--responder", cmd)
        n = self.nota()
        self.assertEqual(n["acertos"], 0)
        self.assertEqual({f["tipo"] for f in n["falhas"][0]["falhas"]}, {"proibido"})

    def test_negacao_nao_dispara_proibido(self):
        p = pergunta(1)
        self.assertEqual(P.pontua_resposta(p, "Chromium. A prefeitura não usa o Firefox."), [])

    def test_comando_que_falha_vira_falha_por_pergunta(self):
        itens = conjunto()
        cmd = self.script("quebra.sh", "#!/bin/sh\necho erro >&2\nexit 3\n")
        r = self.cli(itens, "--responder", cmd)
        self.assertEqual(r.returncode, 0)
        n = self.nota()
        self.assertEqual(n["acertos"], 0)
        self.assertEqual(n["falhas"][0]["falhas"][0]["tipo"], "erro_comando")

    def test_comando_inexistente_nao_derruba_o_executor(self):
        itens = conjunto()
        r = self.cli(itens, "--responder", str(self.tmp / "nao-existe"))
        self.assertEqual(r.returncode, 0)
        self.assertEqual(self.nota()["falhas"][0]["falhas"][0]["tipo"], "erro_comando")

    def test_pergunta_vai_no_stdin(self):
        itens = conjunto(50)
        log = self.tmp / "log.txt"
        cmd = self.script("eco.py", (
            f"#!{PY}\nimport sys\nt=sys.stdin.read()\nopen({str(log)!r},'a').write(t+'\\n')\nprint('Chromium')\n"))
        self.cli(itens, "--responder", cmd)
        linhas = log.read_text().splitlines()
        self.assertEqual(len(linhas), 50)
        self.assertEqual(linhas[0], itens[0]["pergunta"])

    def test_respostas_jsonl_com_faltantes(self):
        itens = conjunto()
        arq = self.tmp / "r.jsonl"
        linhas = [json.dumps({"id": p["id"], "resposta": "Chromium"}) for p in itens[:30]]
        arq.write_text("\n".join(linhas) + "\n\n")
        r = self.cli(itens, "--respostas", str(arq))
        self.assertEqual(r.returncode, 0)
        n = self.nota()
        self.assertEqual((n["acertos"], n["total"]), (30, 50))
        self.assertEqual(n["falhas"][0]["falhas"][0]["tipo"], "sem_resposta")
        self.assertEqual(n["por_tipo"]["decisao"], {"total": 50, "acertos": 30})

    def test_respostas_jsonl_invalido(self):
        arq = self.tmp / "r.jsonl"
        arq.write_text("não é json\n")
        r = self.cli(conjunto(), "--respostas", str(arq))
        self.assertEqual(r.returncode, 2)

    def test_funcao_executa_cmd_respeita_timeout(self):
        cmd = self.script("lento.sh", "#!/bin/sh\nsleep 5\n")
        texto, erro = P.executa_cmd(cmd, "x", 1)
        self.assertIsNone(texto)
        self.assertIn("erro_comando", erro)


class Repositorio(unittest.TestCase):
    """Garantias estruturais sobre os arquivos entregues (leitura apenas)."""

    def test_golden_set_real_tem_pelo_menos_50_e_todos_os_dominios(self):
        itens = P.carrega(AQUI / "perguntas.yaml")
        self.assertGreaterEqual(len(itens), 50)
        self.assertLessEqual(len(itens), 80)
        self.assertEqual({p["dominio"] for p in itens}, P.DOMINIOS)
        self.assertEqual({p["tipo"] for p in itens}, P.TIPOS)

    def test_golden_set_real_cobre_os_casos_dificeis(self):
        itens = P.carrega(AQUI / "perguntas.yaml")
        texto = json.dumps(itens, ensure_ascii=False)
        for termo in ("duas-edicoes-lite-e-comum", "chromium-navegador-padrao", "base-da-distro",
                      "imutavel-preferido", "instalador-e-provisionamento", "servidor-de-identidade",
                      "configuracao-como-codigo", "Co-Authored-By", "Terraform", "Firefox"):
            self.assertIn(termo, texto, termo)
        self.assertGreaterEqual(sum(p["status_fonte"] == "Proposto" for p in itens), 8)

    def test_roteiros_definem_formato_com_arquivo_linha_severidade_sugestao(self):
        for nome in ("consistencia", "auditor", "redacao"):
            t = (AQUI / "roteiros" / f"{nome}.md").read_text(encoding="utf-8")
            self.assertIn("| # | Arquivo:linha | Severidade | Achado | Sugestão |", t, nome)
            self.assertIn(f"-{nome}.md", t, nome)
            self.assertIn("lab/resultados/avaliacoes/", t, nome)

    def test_roteiro_auditor_tem_dez_perguntas(self):
        t = (AQUI / "roteiros" / "auditor.md").read_text(encoding="utf-8")
        numeradas = re.findall(r"^\d+\. \*\*", t, re.MULTILINE)
        self.assertEqual(len(numeradas), 10)

    def test_roteiro_redacao_cita_regra_de_manuscrito(self):
        t = (AQUI / "roteiros" / "redacao.md").read_text(encoding="utf-8")
        for termo in ("ainda falta", "gh issue create", "manuscrito"):
            self.assertIn(termo, t)


class EsquemaRelatorio(unittest.TestCase):
    def carrega(self, nome):
        return json.loads((AQUI / "exemplos" / nome).read_text(encoding="utf-8"))

    def test_esquema_e_2020_12_e_valido(self):
        from jsonschema import Draft202012Validator
        s = json.loads((AQUI / "relatorio-agente.schema.json").read_text(encoding="utf-8"))
        self.assertIn("2020-12", s["$schema"])
        Draft202012Validator.check_schema(s)

    def test_exemplo_valido_passa(self):
        self.assertEqual(V.valida(self.carrega("relatorio-valido.json")), [])

    def test_exemplo_invalido_falha_pelos_motivos_certos(self):
        erros = "\n".join(V.valida(self.carrega("relatorio-invalido.json")))
        self.assertIn("'comando' is a required property", erros)
        self.assertIn("'mantido' is a required property", erros)
        self.assertIn("arquivos/0", erros)
        self.assertIn("achados/0/severidade", erros)

    def test_provado_exige_comando_nao_vazio(self):
        r = self.carrega("relatorio-valido.json")
        r["provado"][0]["comando"] = "   "
        self.assertTrue(V.valida(r))
        r["provado"][0]["comando"] = ""
        self.assertTrue(V.valida(r))

    def test_campo_extra_e_recusado(self):
        r = self.carrega("relatorio-valido.json")
        r["extra"] = 1
        self.assertTrue(V.valida(r))

    def test_cada_campo_obrigatorio_faz_falta(self):
        base = self.carrega("relatorio-valido.json")
        for campo in list(base):
            r = copy.deepcopy(base)
            del r[campo]
            self.assertTrue(V.valida(r), campo)

    def test_spec_em_ajustes_tem_formato_dominio_nome(self):
        r = self.carrega("relatorio-valido.json")
        r["ajustes_specs"][0]["spec"] = "007-avaliacao"
        self.assertTrue(V.valida(r))

    def test_cli(self):
        v = AQUI / "validar_relatorio.py"
        ok = subprocess.run([PY, str(v), str(AQUI / "exemplos/relatorio-valido.json")], capture_output=True, text=True)
        ruim = subprocess.run([PY, str(v), str(AQUI / "exemplos/relatorio-invalido.json")], capture_output=True, text=True)
        self.assertEqual(ok.returncode, 0)
        self.assertEqual(ruim.returncode, 1)
        self.assertIn("INVÁLIDO", ruim.stdout)


if __name__ == "__main__":
    unittest.main()
