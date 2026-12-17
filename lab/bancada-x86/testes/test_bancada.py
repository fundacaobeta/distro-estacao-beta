"""Testes da bancada x86 que rodam em qualquer maquina (sem Docker, sem rede, sem root).

Cobrem: esquema e validador, bibliotecas shell (saida valida e sanitizada), cabecalho dos modulos,
preparar.sh, coletar-relatorio.sh e a deteccao do nivel x86-64 com cpuinfo de referencia.
Rodar: python3 -m unittest discover -s lab/bancada-x86/testes
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ_BANCADA = os.path.dirname(AQUI)
REPO = os.path.dirname(os.path.dirname(RAIZ_BANCADA))
sys.path.insert(0, RAIZ_BANCADA)
import validar_bancada as v  # noqa: E402

BASH = shutil.which("bash")
ENV_BASE = dict(os.environ, BETA_AMB_RAPIDO="1", LC_ALL="C")


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        return f.read()


def gravar(caminho, texto):
    with open(caminho, "w", encoding="utf-8") as f:
        f.write(texto)


def sh(cmd, env=None, cwd=None, entrada=None):
    e = dict(ENV_BASE)
    e.update(env or {})
    return subprocess.run([BASH, "-c", cmd], capture_output=True, text=True, env=e, cwd=cwd, input=entrada, timeout=120)


class TestEsquema(unittest.TestCase):
    def test_constantes_batem_com_o_json_schema(self):
        s = json.loads(ler(os.path.join(RAIZ_BANCADA, "esquema", "beta.bancada.v1.schema.json")))
        p = s["properties"]
        self.assertEqual(tuple(p["tipo"]["enum"]), v.TIPOS)
        self.assertEqual(tuple(p["resultado"]["enum"]), v.RESULTADOS)
        amb = p["ambiente"]
        self.assertEqual(tuple(amb["required"]), v.AMB_OBRIG)
        self.assertEqual(tuple(amb["properties"]["motor"]["enum"]), v.MOTORES)
        self.assertEqual(tuple(amb["properties"]["secure_boot"]["enum"]), v.SECURE_BOOT)
        self.assertEqual(tuple(amb["properties"]["tpm"]["enum"]), v.TPM)
        self.assertEqual(set(p), v.CAMPOS)
        self.assertEqual(set(amb["properties"]), set(v.AMB_OBRIG) | set(v.AMB_OPC))

    # CA2 laboratorio/bancada-x86
    def test_exemplo_valido(self):
        n, erros = v.validar_arquivo(os.path.join(AQUI, "exemplos", "valido.jsonl"), True, True)
        self.assertEqual(erros, [])
        self.assertEqual(n, 8)

    # CA2 laboratorio/bancada-x86
    def test_exemplos_invalidos_sao_recusados_pela_razao_certa(self):
        linhas = [l.split("\t") for l in ler(os.path.join(AQUI, "exemplos", "esperado.tsv")).splitlines() if not l.startswith("#") and l.strip()]
        self.assertGreaterEqual(len(linhas), 10)
        for arq, trecho in linhas:
            _, erros = v.validar_arquivo(os.path.join(AQUI, "exemplos", arq), True, True)
            self.assertTrue(any(trecho in e for e in erros), f"{arq}: esperava '{trecho}' em {erros}")

    def test_privacidade_nao_acusa_falso_positivo_comum(self):
        for ok in ("/home/betacomum/area", "versao 4.14.11-1", "kernel 6.12.48+deb13", "DNS 8.8.8.8 e 203.0.113.7", "10.0.2.2", "usuario@" ):
            self.assertEqual(v.achados_privacidade(ok), [], ok)
        self.assertTrue(v.achados_privacidade("ip 200.201.10.5"))

    def test_cli_codigos_de_saida(self):
        ok = subprocess.run([sys.executable, os.path.join(RAIZ_BANCADA, "validar_bancada.py"), os.path.join(AQUI, "exemplos", "valido.jsonl")])
        ruim = subprocess.run([sys.executable, os.path.join(RAIZ_BANCADA, "validar_bancada.py"), os.path.join(AQUI, "exemplos", "invalido-json.jsonl")], capture_output=True)
        uso = subprocess.run([sys.executable, os.path.join(RAIZ_BANCADA, "validar_bancada.py")], capture_output=True)
        self.assertEqual((ok.returncode, ruim.returncode, uso.returncode), (0, 1, 2))


@unittest.skipUnless(BASH, "precisa de bash")
class TestBibliotecas(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="beta-bancada-teste-")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.env = {"BANCADA_SAIDA_BASE": self.tmp, "BANCADA_EXECUCAO": "teste1"}

    def modulo_falso(self, requer="", comandos=""):
        p = os.path.join(self.tmp, "99-falso.sh")
        gravar(p, f"""#!/usr/bin/env bash
# bancada-titulo: Modulo de teste
# bancada-requer: {requer}
# bancada-comandos: {comandos}
. "{RAIZ_BANCADA}/lib/bancada.sh"
b_inicio "99-falso" "$0"
b_teste um ok "Passa" esperado obtido
b_teste dois falha "Falha com dados pessoais: /home/fulano/x, fulano@exemplo.org, 52:54:00:12:34:56" esperado obtido
b_teste tres pulado "Pulado" "" "" "motivo qualquer"
b_teste "Quatro.X" info "Aspas \\" e barra \\\\ e tab\ttab" "" "valor"
b_humano 1 cinco "Faca isto" "Veja aquilo"
b_medida meu-numero 12.5 MB "base=fedora;ram=2048"
b_medida invalida abc MB
b_confere seis "Igual" a a
b_fim
""")
        return p

    def test_saida_valida_e_sanitizada(self):
        p = self.modulo_falso()
        r = sh(f'bash "{p}"; echo rc=$?', self.env)
        self.assertIn("rc=1", r.stdout, r.stdout + r.stderr)  # houve falha
        arq = os.path.join(self.tmp, "teste1", "99-falso.jsonl")
        n, erros = v.validar_arquivo(arq, True, True)
        self.assertEqual(erros, [], erros)
        txt = ler(arq)
        for vazou in ("fulano", "52:54:00"):
            self.assertNotIn(vazou, txt)
        self.assertIn("<email>", txt)
        self.assertIn("<mac>", txt)
        regs = [json.loads(l) for l in txt.splitlines()]
        self.assertEqual([r["resultado"] for r in regs if r["tipo"] == "teste"], ["ok", "falha", "pulado", "info", "humano", "info", "ok"])
        self.assertEqual(next(r for r in regs if r["tipo"] == "medida")["contexto"], {"base": "fedora", "ram": 2048})
        self.assertIn("quatro.x", [r.get("teste") for r in regs])

    def test_requisito_ausente_pula_o_modulo_sem_executar_o_resto(self):
        p = self.modulo_falso(requer="x86_64 nao-existe", comandos="comando-que-nao-existe-xyz")
        r = sh(f'bash "{p}"; echo rc=$?', dict(self.env, BETA_BANCADA_IGNORAR="x86_64"))
        self.assertIn("rc=0", r.stdout)
        regs = [json.loads(l) for l in ler(os.path.join(self.tmp, "teste1", "99-falso.jsonl")).splitlines()]
        testes = [x for x in regs if x["tipo"] == "teste"]
        self.assertEqual(len(testes), 1)
        self.assertEqual(testes[0]["resultado"], "pulado")
        self.assertIn("comando-que-nao-existe-xyz", testes[0]["motivo"])
        self.assertIn("requisito desconhecido", testes[0]["motivo"])

    # CA3 laboratorio/bancada-x86
    def test_confirmacao_recusa_sem_terminal_e_sem_variavel(self):
        r = sh(f'. "{RAIZ_BANCADA}/lib/bancada.sh"; amb_detectar; b_confirmar_descartavel "teste" </dev/null; echo rc=$?', self.env)
        self.assertIn("rc=1", r.stdout)
        self.assertIn("ATENCAO", r.stderr)
        # a variavel de automacao so vale em VM; aqui forcamos o tipo de ambiente
        r = sh(f'. "{RAIZ_BANCADA}/lib/bancada.sh"; amb_detectar; AMB_VIRT=kvm; b_confirmar_descartavel "teste" </dev/null; echo rc=$?', dict(self.env, BETA_BANCADA_CONFIRMO="SIM-DESCARTAVEL"))
        self.assertIn("rc=0", r.stdout)
        r = sh(f'. "{RAIZ_BANCADA}/lib/bancada.sh"; amb_detectar; AMB_VIRT=none; b_confirmar_descartavel "teste" </dev/null; echo rc=$?', dict(self.env, BETA_BANCADA_CONFIRMO="SIM-DESCARTAVEL"))
        self.assertIn("rc=1", r.stdout, "maquina fisica nao aceita a confirmacao de VM")

    def test_nivel_x86_com_cpuinfo_de_referencia(self):
        fix = os.path.join(REPO, "ferramentas", "inventario", "testes", "fixtures")
        for nome, nivel in (("core2-v1", "1"), ("nehalem-v2", "2"), ("haswell-v3", "3"), ("pentium4-32bits", "0")):
            arq = os.path.join(fix, f"cpuinfo-{nome}.txt")
            if not os.path.exists(arq):
                self.skipTest("fixtures do inventario ausentes")
            r = sh(f'. "{RAIZ_BANCADA}/lib/ambiente.sh"; BETA_CPUINFO="{arq}" BETA_SEM_LDSO=1 amb_detectar; echo $AMB_X86_NIVEL')
            self.assertEqual(r.stdout.strip().splitlines()[-1], nivel, f"{nome}: {r.stdout}{r.stderr}")

    def test_tokens_de_requisito(self):
        r = sh(f'. "{RAIZ_BANCADA}/lib/ambiente.sh"; AMB_X86=0; AMB_X86_NIVEL=0; AMB_ROOT=0; AMB_RAM_MB=2048; AMB_DISCO_LIVRE_GB=5; AMB_KVM=0; AMB_MOTOR=nenhum; AMB_CONTEINER=1; AMB_SYSTEMD=0; AMB_REDE=0;'
               'for t in x86_64 v2 v3 root kvm motor systemd rede ram4g ram8g disco20g disco10g nao-conteiner; do amb_atende $t && echo "$t=sim" || echo "$t=nao"; done; amb_atende invento; echo "invento=$?"')
        self.assertNotIn("=sim", r.stdout, r.stdout)
        self.assertIn("invento=1", r.stdout)


@unittest.skipUnless(BASH, "precisa de bash")
class TestModulosEPreparar(unittest.TestCase):
    CAB = ("titulo", "tempo", "risco", "requer", "comandos", "pacotes-debian", "pacotes-fedora")
    RISCOS = {"leitura", "altera-etc", "rede", "pesado"}
    ESPERADOS = ["01-inventario", "02-politicas-sistema", "03-rede", "04-wazuh", "05-imagens-bootc", "06-wine", "07-agente", "08-navegador", "09-artcraft", "10-windows"]

    def test_todos_os_modulos_existem_com_cabecalho_e_sintaxe(self):
        achados = sorted(os.path.basename(p)[:-3] for p in glob.glob(os.path.join(RAIZ_BANCADA, "modulos", "*.sh")))
        self.assertEqual(achados, self.ESPERADOS)
        for nome in achados:
            p = os.path.join(RAIZ_BANCADA, "modulos", nome + ".sh")
            txt = ler(p)
            self.assertTrue(txt.startswith("#!/usr/bin/env bash"), nome)
            self.assertTrue(os.access(p, os.X_OK), f"{nome} nao e executavel")
            for k in self.CAB:
                self.assertRegex(txt, rf"(?m)^# bancada-{k}:", f"{nome} sem cabecalho {k}")
            risco = re.search(r"(?m)^# bancada-risco: *(.*)$", txt).group(1).strip()
            self.assertIn(risco, self.RISCOS, nome)
            if risco in ("altera-etc", "rede"):
                self.assertIn("b_confirmar_descartavel", txt, f"{nome} altera o sistema e precisa de confirmacao")
            self.assertEqual(subprocess.run([BASH, "-n", p]).returncode, 0, nome)
            self.assertIn(f'b_inicio "{nome}"', txt)
            # nenhum modulo grava caminho absoluto de maquina
            self.assertNotRegex(txt, r"/Users/|/home/[a-z]+/", nome)

    def test_tokens_do_cabecalho_sao_conhecidos(self):
        conhecidos = {"x86_64", "v2", "v3", "root", "kvm", "motor", "systemd", "rede", "ram4g", "ram8g", "disco20g", "disco10g", "nao-conteiner"}
        for p in glob.glob(os.path.join(RAIZ_BANCADA, "modulos", "*.sh")):
            tokens = re.search(r"(?m)^# bancada-requer:(.*)$", ler(p)).group(1).split()
            self.assertTrue(set(tokens) <= conhecidos, (p, tokens))

    def test_preparar_lista_todos_os_modulos_e_grava_jsonl_valido(self):
        tmp = tempfile.mkdtemp(prefix="beta-bancada-prep-")
        self.addCleanup(shutil.rmtree, tmp, True)
        r = sh(f'bash "{RAIZ_BANCADA}/preparar.sh"; echo rc=$?', {"BANCADA_SAIDA_BASE": tmp, "BANCADA_EXECUCAO": "prep1"})
        self.assertIn("rc=0", r.stdout, r.stdout + r.stderr)
        for nome in self.ESPERADOS:
            self.assertIn(nome, r.stdout)
        self.assertRegex(r.stdout, r"Nivel x86-64")
        n, erros = v.validar_arquivo(os.path.join(tmp, "prep1", "preparar.jsonl"), True, True)
        self.assertEqual(erros, [], erros)
        self.assertEqual(n, 1 + len(self.ESPERADOS))
        # preparar.sh nao instala nada: so escreve dentro da pasta de saida
        arquivos = [os.path.relpath(os.path.join(r_, f), tmp) for r_, _d, fs in os.walk(tmp) for f in fs]
        self.assertTrue(all(a.startswith("prep1") or a == ".atual" for a in arquivos), arquivos)

    def test_modulos_nao_rodam_sem_requisitos_e_gravam_pulado(self):
        # 02 exige root, systemd e fora de conteiner: como nao-root e com ambiente rapido, deve pular sem alterar nada.
        if os.geteuid() == 0:
            self.skipTest("rodando como root: o modulo 02 pediria confirmacao de verdade")
        tmp = tempfile.mkdtemp(prefix="beta-bancada-mod-")
        self.addCleanup(shutil.rmtree, tmp, True)
        for nome in ("02-politicas-sistema", "03-rede", "04-wazuh", "05-imagens-bootc"):
            r = sh(f'bash "{RAIZ_BANCADA}/modulos/{nome}.sh" </dev/null; echo rc=$?', {"BANCADA_SAIDA_BASE": tmp, "BANCADA_EXECUCAO": "mod1"})
            self.assertIn("rc=0", r.stdout, nome + r.stdout + r.stderr)
            n, erros = v.validar_arquivo(os.path.join(tmp, "mod1", nome + ".jsonl"), True, True)
            self.assertEqual(erros, [], erros)
            regs = [json.loads(l) for l in ler(os.path.join(tmp, "mod1", nome + ".jsonl")).splitlines()]
            self.assertEqual([x["resultado"] for x in regs if x["tipo"] == "teste"], ["pulado"], nome)


@unittest.skipUnless(BASH, "precisa de bash")
class TestRelatorio(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="beta-bancada-rel-")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        d = os.path.join(self.tmp, "exec1")
        os.makedirs(d)
        shutil.copy(os.path.join(AQUI, "exemplos", "valido.jsonl"), os.path.join(d, "02-politicas-sistema.jsonl"))
        shutil.copy(os.path.join(AQUI, "exemplos", "valido.jsonl"), os.path.join(d, "preparar.jsonl"))
        gravar(os.path.join(d, "preparar.txt"), "Bancada x86\n  CPU : Intel i5\n")
        os.makedirs(os.path.join(d, "02-politicas-sistema", "desfazer"))
        gravar(os.path.join(d, "02-politicas-sistema", "desfazer", "backup.tar"), "segredo-de-etc")
        self.env = {"BANCADA_SAIDA_BASE": self.tmp}

    def rodar(self, args):
        return sh(f'bash "{RAIZ_BANCADA}/coletar-relatorio.sh" {args}; echo rc=$?', self.env)

    def test_cria_pacote_com_manifest_hashes_e_sem_o_backup(self):
        r = self.rodar("--execucao exec1 --rotulo E2-teste-01")
        self.assertIn("rc=0", r.stdout, r.stdout + r.stderr)
        self.assertIn("COMO ENVIAR", r.stdout)
        tgz = os.path.join(self.tmp, "bancada-exec1-E2-teste-01.tar.gz")
        self.assertTrue(os.path.exists(tgz))
        self.assertTrue(os.path.exists(tgz + ".sha256"))
        with tarfile.open(tgz) as t:
            nomes = t.getnames()
            self.assertFalse([n for n in nomes if "backup" in n or "desfazer" in n], nomes)
            m = json.load(t.extractfile("bancada-exec1-E2-teste-01/manifest.json"))
            import hashlib
            for a in m["arquivos"]:
                dados = t.extractfile("bancada-exec1-E2-teste-01/" + a["caminho"]).read()
                self.assertEqual(hashlib.sha256(dados).hexdigest(), a["sha256"], a["caminho"])
        self.assertEqual(m["esquema"], "beta.bancada.relatorio/v1")
        self.assertEqual(m["rotulo"], "E2-teste-01")
        self.assertEqual(m["modulos"]["02-politicas-sistema"]["humano"], 1)
        self.assertEqual(m["ambiente"]["arquitetura"], "x86_64")

    def test_recusa_dado_pessoal_e_rotulo_invalido(self):
        d = os.path.join(self.tmp, "exec1")
        shutil.copy(os.path.join(AQUI, "exemplos", "invalido-privacidade-email.jsonl"), os.path.join(d, "04-wazuh.jsonl"))
        r = self.rodar("--execucao exec1")
        self.assertIn("rc=1", r.stdout)
        self.assertIn("RECUSADO", r.stderr)
        self.assertFalse(glob.glob(os.path.join(self.tmp, "*.tar.gz")))
        os.remove(os.path.join(d, "04-wazuh.jsonl"))
        self.assertIn("rc=2", self.rodar("--execucao exec1 --rotulo 'joao da silva'").stdout)

    def test_lista_nao_cria_arquivo_e_nao_envia(self):
        r = self.rodar("--execucao exec1 --lista")
        self.assertIn("rc=0", r.stdout)
        self.assertFalse(glob.glob(os.path.join(self.tmp, "*.tar.gz")))
        src = ler(os.path.join(RAIZ_BANCADA, "coletar-relatorio.sh"))
        for proibido in ("curl ", "scp ", "rsync ", "gh ", "mail ", "wget "):
            self.assertNotIn(proibido, re.sub(r"(?m)^\s*#.*$", "", src.split("cat <<FIM")[0]), f"o relatorio nao pode enviar ({proibido})")


def ler_tolerante(p):
    with open(p, encoding="utf-8", errors="replace") as f:
        return f.read()


class TestHigiene(unittest.TestCase):
    def test_sem_segredos_nem_caminhos_absolutos_no_repositorio(self):
        padroes = [r"BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY", r"(?i)password\s*=\s*\"[^$\"]", r"/Users/[a-z]+", r"ghp_[A-Za-z0-9]{20,}"]
        for r_, _d, fs in os.walk(RAIZ_BANCADA):
            if "saida" in r_.split(os.sep) or "__pycache__" in r_:
                continue
            for f in fs:
                p = os.path.join(r_, f)
                if p.endswith(".pyc") or f == "test_bancada.py":
                    continue
                txt = ler_tolerante(p)
                for pad in padroes:
                    self.assertIsNone(re.search(pad, txt), f"{p}: {pad}")


if __name__ == "__main__":
    unittest.main()
