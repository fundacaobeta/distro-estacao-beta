"""Testes das regras R1 (proibidos) e R3 (pulados). Só fixtures em diretório temporário; o repositório real
só é lido (config/proibidos.yaml e os scripts de ci/)."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.abspath(os.path.join(AQUI, "..", "..", ".."))
PROIBIDOS = os.path.join(AQUI, "proibidos.py")
PULADOS = os.path.join(AQUI, "pulados.py")
REGRAS_REAIS = os.path.join(RAIZ, "config/proibidos.yaml")

sys.path.insert(0, AQUI)
import proibidos  # noqa: E402
import pulados  # noqa: E402


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        return json.load(f)


def escrever(raiz, rel, texto):
    caminho = os.path.join(raiz, rel)
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    with open(caminho, "w", encoding="utf-8") as f:
        f.write(textwrap.dedent(texto))
    return caminho


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="beta-regras-")
        self.addCleanup(shutil.rmtree, self.tmp, ignore_errors=True)


class ProibidosComRegrasReais(Base):
    """CA1: as regras reais pegam o que as ADRs proíbem numa árvore plantada."""

    def setUp(self):
        super().setUp()
        # As ADRs que as regras citam precisam existir na raiz de teste.
        for adr in os.listdir(os.path.join(RAIZ, "docs/adr")):
            d = os.path.join(RAIZ, "docs/adr", adr)
            if os.path.isdir(d):
                for f in os.listdir(d):
                    escrever(self.tmp, f"docs/adr/{adr}/{f}", "# adr\n")

    def rodar(self):
        saida = os.path.join(self.tmp, "saida.json")
        p = subprocess.run([sys.executable, PROIBIDOS, "--raiz", self.tmp, "--regras", REGRAS_REAIS, "--json", saida],
                           capture_output=True, text=True)
        achados = ler(saida)["achados"] if os.path.exists(saida) else []
        return p, achados

    def bloqueios(self, achados):
        return {(a["id"], a["arquivo"]) for a in achados if a["estado"] == "violacao" and a["nivel"] == "bloqueia"}

    def test_arvore_limpa_passa(self):
        escrever(self.tmp, "estacao/imagens/debian/Containerfile", """\
            FROM debian:13@sha256:%s
            RUN apt-get update && apt-get install -y --no-install-recommends chromium \\
                && apt-get purge -y flatpak || true
            """ % ("a" * 64))
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        self.assertEqual(achados, [])

    def test_firefox_esr_em_lista_de_pacotes_e_containerfile(self):
        escrever(self.tmp, "estacao/imagens/debian/Containerfile", """\
            FROM debian:13@sha256:%s
            RUN apt-get install -y \\
                chromium \\
                firefox-esr
            """ % ("a" * 64))
        escrever(self.tmp, "lab/pendrive/live/inclusao.txt", "chromium\nfirefox-esr\n")
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 1, p.stdout)
        self.assertIn(("firefox", "estacao/imagens/debian/Containerfile"), self.bloqueios(achados))
        self.assertIn(("firefox", "lab/pendrive/live/inclusao.txt"), self.bloqueios(achados))
        self.assertIn("estacao/chromium-navegador-padrao", p.stdout)

    def test_libreoffice_barrado_na_imagem_e_aceito_no_laboratorio(self):
        escrever(self.tmp, "estacao/imagens/debian/Containerfile", "RUN apt-get install -y libreoffice-writer\n")
        escrever(self.tmp, "lab/office/Dockerfile.layout", "RUN apt-get install -y libreoffice-writer-nogui\n")
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 1)
        b = self.bloqueios(achados)
        self.assertIn(("libreoffice", "estacao/imagens/debian/Containerfile"), b)
        self.assertNotIn(("libreoffice", "lab/office/Dockerfile.layout"), b)
        excecoes = [a for a in achados if a["estado"] == "excecao"]
        self.assertTrue(any(a["arquivo"] == "lab/office/Dockerfile.layout" and a["motivo"] for a in excecoes))

    def test_so_a_excecao_do_laboratorio_passa(self):
        escrever(self.tmp, "lab/office/Dockerfile.layout", "RUN apt-get install -y libreoffice-writer-nogui\n")
        p, _ = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout)

    def test_cada_item_bloqueante_tem_um_caso_plantado(self):
        casos = {
            ("fontes-microsoft", "estacao/imagens/debian/Containerfile"): "RUN apt-get install -y ttf-mscorefonts-installer\n",
            ("fontes-microsoft", "estacao/pacotes/fontes/arial.ttf"): "x\n",
            ("fleet-pago", "alicerce/control/poc/fleet/compose.yml"): "services:\n  fleet:\n    environment:\n      FLEET_LICENSE_KEY: abc\n",
            ("ubuntu-pro", "estacao/imagens/debian/Containerfile.comum"): "RUN pro attach TOKEN\n",
            ("dokploy-proprietary", "alicerce/infra/modulos/servicos-base/main.tf"): 'image = "dokploy/dokploy:latest"\n',
            ("produtos-pagos", "alicerce/infra/modulos/diretorio/main.tf"): 'image = "stalwart-enterprise"\n',
            ("flatpak-snap", "estacao/imagens/alma-atomic/Containerfile"): "RUN dnf install -y flatpak\n",
            ("terraform", "alicerce/infra/testar.sh"): "terraform apply -auto-approve\n",
            ("elasticsearch", "lab/deteccao/compose.yml"): "image: docker.elastic.co/elasticsearch/elasticsearch:8\n",
            ("cosign-keyless", "ci/cadeia/assinar.sh"): "cosign sign ghcr.io/x/y@sha256:abc\n",
        }
        for (iid, rel), texto in casos.items():
            escrever(self.tmp, rel, texto)
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 1)
        b = self.bloqueios(achados)
        for chave in casos:
            self.assertIn(chave, b, f"nao pegou {chave}")

    def test_cosign_com_chave_local_passa(self):
        escrever(self.tmp, "ci/cadeia/assinar.sh", "cosign sign --key cosign.key ghcr.io/x/y@sha256:abc\n")
        p, _ = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout)

    def test_docs_e_readme_nao_sao_varridos(self):
        escrever(self.tmp, "docs/specs/x/plan.md", "apt-get install -y firefox-esr\n")
        escrever(self.tmp, "alicerce/x/README.md", "apt-get install -y firefox-esr\n")
        escrever(self.tmp, "alicerce/x/ESTUDO.md", "apt-get install -y firefox-esr\n")
        escrever(self.tmp, "pesquisa/a/b.sh", "apt-get install -y firefox-esr\n")
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertEqual(achados, [])

    def test_diretorios_ignorados_nao_sao_varridos(self):
        escrever(self.tmp, "alicerce/control/poc/segredos/fleet-src/x/compose.yml", "FLEET_LICENSE_KEY: abc\n")
        escrever(self.tmp, "lab/corpus/arquivos/a.sh", "apt-get install -y firefox-esr\n")
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertEqual(achados, [])

    def test_pinagem_e_so_aviso(self):
        escrever(self.tmp, "lab/x/Dockerfile", "FROM debian:13\n")
        escrever(self.tmp, ".github/workflows/ci.yml", "jobs:\n  a:\n    steps:\n      - uses: actions/checkout@v4\n")
        p, achados = self.rodar()
        self.assertEqual(p.returncode, 0, p.stdout)
        self.assertEqual({a["id"] for a in achados}, {"from-sem-digest", "acao-sem-sha"})

    def test_acao_fixada_por_sha_e_from_com_digest_ou_estagio_passam(self):
        sha = "3d3c42e5aac5ba805825da76410c181273ba90b1"
        escrever(self.tmp, ".github/workflows/ci.yml", f"      - uses: actions/checkout@{sha} # v7\n")
        escrever(self.tmp, "lab/x/Dockerfile", f"FROM debian:13@sha256:{'b' * 64} AS base\nFROM base\nFROM scratch\nFROM ${{IMG}}\n")
        _, achados = self.rodar()
        self.assertEqual(achados, [])

    def test_regras_reais_citam_adrs_existentes(self):
        dados, erros = proibidos.carregar_regras(REGRAS_REAIS)
        self.assertEqual(erros, [])
        for item in dados["itens"]:
            self.assertTrue(os.path.isfile(os.path.join(RAIZ, "docs/adr", item["adr"] + ".md")), item["id"])
            for exc in item.get("excecoes", []) or []:
                self.assertTrue(exc["motivo"].strip(), item["id"])


class ProibidosComRegrasMinimas(Base):
    def rodar(self, regras):
        escrever(self.tmp, "regras.yaml", regras)
        escrever(self.tmp, "docs/adr/d/a.md", "# a\n")
        return subprocess.run([sys.executable, PROIBIDOS, "--raiz", self.tmp, "--regras", os.path.join(self.tmp, "regras.yaml"),
                               "--json", os.path.join(self.tmp, "o.json")], capture_output=True, text=True)

    def test_excecao_sem_motivo_e_erro(self):
        p = self.rodar("""\
            produto: ["**/*.sh"]
            itens:
              - id: x
                descricao: d
                adr: d/a
                padrao: foo
                excecoes: [{caminho: "a/**"}]
            """)
        self.assertEqual(p.returncode, 1)
        self.assertIn("sem motivo", p.stderr)

    def test_adr_inexistente_e_erro(self):
        p = self.rodar("""\
            produto: ["**/*.sh"]
            itens:
              - {id: x, descricao: d, adr: d/nao-existe, padrao: foo}
            """)
        self.assertEqual(p.returncode, 1)
        self.assertIn("ADR inexistente", p.stderr)

    def test_excecao_sem_uso_vira_aviso_e_nao_bloqueia(self):
        escrever(self.tmp, "a/x.sh", "echo ok\n")
        p = self.rodar("""\
            produto: ["**/*.sh"]
            itens:
              - id: x
                descricao: d
                adr: d/a
                padrao: foo
                excecoes: [{caminho: "z/**", motivo: porque}]
            """)
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn("excecao sem uso", p.stdout)

    def test_item_aviso_nao_bloqueia_e_item_bloqueia_bloqueia(self):
        escrever(self.tmp, "a/x.sh", "foo\nbar\n")
        base = """\
            produto: ["**/*.sh"]
            itens:
              - {id: x, descricao: d, adr: d/a, padrao: '^foo', nivel: NIVEL}
            """
        self.assertEqual(self.rodar(base.replace("NIVEL", "aviso")).returncode, 0)
        self.assertEqual(self.rodar(base.replace("NIVEL", "bloqueia")).returncode, 1)


class Contagem(unittest.TestCase):
    def test_resumo_vale_sozinho_e_soma(self):
        t = "ok   - a\nRESUMO ok=3 falhou=1 pulado=2\nRESUMO ok=1 falhou=0 pulado=0\npulado x\n"
        self.assertEqual(pulados.contar(t)[:3], (4, 1, 2))

    def test_unittest_com_pulados_e_falhas(self):
        t = "Ran 10 tests in 1s\n\nOK (skipped=4)\n"
        self.assertEqual(pulados.contar(t)[:3], (6, 0, 4))
        t = "Ran 10 tests in 1s\n\nFAILED (failures=2, errors=1, skipped=3)\n"
        self.assertEqual(pulados.contar(t)[:3], (4, 3, 3))
        self.assertEqual(pulados.contar("Ran 5 tests in 1s\n\nOK\n")[:3], (5, 0, 0))

    def test_mensagens_de_pulo_e_aviso(self):
        t = "AVISO: minisign nao encontrado; testes serao pulados\nrede: testes em conteiner pulados (BETA_COM_DOCKER=1)\n(pulado) checagem\n"
        self.assertEqual(pulados.contar(t)[:3], (0, 0, 2))

    def test_cargo_e_node(self):
        self.assertEqual(pulados.contar("test result: ok. 7 passed; 1 failed; 2 ignored; 0 measured\n")[:3], (7, 1, 2))
        self.assertEqual(pulados.contar("ℹ pass 5\nℹ fail 0\nℹ skipped 2\n")[:3], (5, 0, 2))

    def test_marcadores(self):
        t = "ok    a\nOK    b\nFALHA: c\nlab/dns: ok\n"
        self.assertEqual(pulados.contar(t)[:3], (3, 1, 0))


class Comparacao(Base):
    """CA3: transformar um teste em pulado sem atualizar a base faz falhar."""

    def setUp(self):
        super().setUp()
        self.saida = os.path.join(self.tmp, "saida.json")
        self.base = os.path.join(self.tmp, "base.json")

    def gravar(self, caminho, scripts):
        with open(caminho, "w") as f:
            json.dump({"scripts": scripts}, f)

    def rec(self, ok, pulado, falhou=0, rc=0):
        return {"area": "lab", "comando": "sh lab/x/testar.sh", "ok": ok, "falhou": falhou, "pulado": pulado, "rc": rc}

    def comparar(self, *extra):
        return subprocess.run([sys.executable, PULADOS, "--comparar", "--saida", self.saida, "--base", self.base, *extra],
                              capture_output=True, text=True)

    def test_pulado_a_mais_bloqueia(self):
        self.gravar(self.base, {"lab|sh lab/x/testar.sh": self.rec(10, 1)})
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(9, 2)})
        p = self.comparar()
        self.assertEqual(p.returncode, 1, p.stdout)
        self.assertIn("subiu de 1 para 2", p.stdout)

    def test_igual_ou_menor_passa_e_menor_avisa(self):
        self.gravar(self.base, {"lab|sh lab/x/testar.sh": self.rec(10, 2)})
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(10, 2)})
        self.assertEqual(self.comparar().returncode, 0)
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(11, 1)})
        p = self.comparar()
        self.assertEqual(p.returncode, 0)
        self.assertIn("caiu de 2 para 1", p.stdout)

    def test_script_novo_com_pulado_bloqueia_e_sem_pulado_passa(self):
        self.gravar(self.base, {})
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(10, 1)})
        self.assertEqual(self.comparar().returncode, 1)
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(10, 0)})
        self.assertEqual(self.comparar().returncode, 0)

    def test_sem_medicao_avisa_e_nao_bloqueia(self):
        p = self.comparar()
        self.assertEqual(p.returncode, 0)
        self.assertIn("sem medicao", p.stdout)

    def test_atualizar_base_libera_a_subida(self):
        self.gravar(self.base, {"lab|sh lab/x/testar.sh": self.rec(10, 1)})
        self.gravar(self.saida, {"lab|sh lab/x/testar.sh": self.rec(9, 2)})
        self.assertEqual(self.comparar().returncode, 1)
        p = subprocess.run([sys.executable, PULADOS, "--atualizar-base", "--saida", self.saida, "--base", self.base],
                           capture_output=True, text=True)
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertEqual(ler(self.base)["scripts"]["lab|sh lab/x/testar.sh"]["pulado"], 2)
        self.assertEqual(self.comparar().returncode, 0)


class CiTestar(Base):
    """O ci/testar.sh mantém a saída e o código de saída e grava a contagem."""

    def montar(self):
        shutil.copy(os.path.join(RAIZ, "ci/testar.sh"), os.path.join(self.tmp, "ci_testar.sh"))
        os.makedirs(os.path.join(self.tmp, "ci"))
        shutil.move(os.path.join(self.tmp, "ci_testar.sh"), os.path.join(self.tmp, "ci/testar.sh"))
        os.makedirs(os.path.join(self.tmp, "ferramentas/avaliacao/regras"))
        shutil.copy(PULADOS, os.path.join(self.tmp, "ferramentas/avaliacao/regras/pulados.py"))
        escrever(self.tmp, "lab/a/testar.sh", """\
            echo "Ran 4 tests in 0.1s"
            echo
            echo "OK (skipped=1)"
            echo "mensagem de erro" >&2
            exit 3
            """)
        escrever(self.tmp, "lab/b/testar.sh", 'echo "RESUMO ok=2 falhou=0 pulado=0"\n')

    def test_saida_codigo_e_contagem(self):
        self.montar()
        env = dict(os.environ, PY=sys.executable)
        p = subprocess.run(["sh", os.path.join(self.tmp, "ci/testar.sh"), "lab"], capture_output=True, text=True, env=env)
        self.assertEqual(p.returncode, 3, p.stdout + p.stderr)
        self.assertIn("OK (skipped=1)", p.stdout)
        self.assertIn("mensagem de erro", p.stdout)  # stderr segue visível (junto da saída padrão)
        dados = ler(os.path.join(self.tmp, "ferramentas/avaliacao/saida/pulados.json"))["scripts"]
        self.assertEqual(dados["lab|sh lab/a/testar.sh"]["pulado"], 1)
        self.assertEqual(dados["lab|sh lab/a/testar.sh"]["rc"], 3)

    def test_sucesso_roda_todos_e_grava_cada_um(self):
        self.montar()
        os.remove(os.path.join(self.tmp, "lab/a/testar.sh"))
        env = dict(os.environ, PY=sys.executable)
        p = subprocess.run(["sh", os.path.join(self.tmp, "ci/testar.sh"), "lab"], capture_output=True, text=True, env=env)
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        dados = ler(os.path.join(self.tmp, "ferramentas/avaliacao/saida/pulados.json"))["scripts"]
        self.assertEqual(dados["lab|sh lab/b/testar.sh"]["ok"], 2)

    def test_area_desconhecida_continua_codigo_2(self):
        self.montar()
        p = subprocess.run(["sh", os.path.join(self.tmp, "ci/testar.sh"), "nada"], capture_output=True, text=True)
        self.assertEqual(p.returncode, 2)

    def test_area_ci_nao_chama_a_si_mesma(self):
        self.montar()
        escrever(self.tmp, "ci/cadeia/testar.sh", 'echo "ok   - x"\n')
        env = dict(os.environ, PY=sys.executable)
        p = subprocess.run(["sh", os.path.join(self.tmp, "ci/testar.sh"), "ci"], capture_output=True, text=True, env=env)
        self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
        self.assertIn("ci/cadeia/testar.sh", p.stdout)
        self.assertEqual(p.stdout.count("==> [ci] sh"), 1)


if __name__ == "__main__":
    unittest.main()
