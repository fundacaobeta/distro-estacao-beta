"""beta-firstboot em raiz temporaria (sem Docker, sem root): manifesto integro, adulterado, esquema, catalogo."""
import copy
import hashlib
import importlib.machinery
import importlib.util
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import jsonschema

RAIZ = Path(__file__).resolve().parents[4]
FB = RAIZ / "estacao" / "instalador" / "firstboot"
SCRIPT = FB / "beta-firstboot"
ESQUEMA_INST = RAIZ / "estacao" / "instalador" / "decisao" / "esquema" / "beta.instalacao.v1.schema.json"
EXEMPLO = RAIZ / "estacao" / "instalador" / "decisao" / "exemplos" / "manifesto-exemplo.json"
CATALOGO = RAIZ / "config" / "nucleo" / "perfis.yaml"
POLITICAS = RAIZ / "estacao" / "politicas"
AGORA = "2026-02-01T08:00:00Z"

_loader = importlib.machinery.SourceFileLoader("beta_firstboot", str(SCRIPT))
_spec = importlib.util.spec_from_loader("beta_firstboot", _loader)
fb = importlib.util.module_from_spec(_spec)
_loader.exec_module(fb)


def json_canonico(o):
    return json.dumps(o, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()


def selar(raiz):
    p = Path(raiz, fb.MANIFESTO)
    Path(raiz, fb.SELO).write_text(hashlib.sha256(p.read_bytes()).hexdigest() + "  instalacao.json\n")


def regravar(raiz, m, refazer_hash=False, refazer_selo=False):
    if refazer_hash:
        m["hash_configuracao"] = hashlib.sha256(json_canonico(m["configuracao"])).hexdigest()
    Path(raiz, fb.MANIFESTO).write_text(json.dumps(m, indent=2, sort_keys=True))
    if refazer_selo:
        selar(raiz)


def montar_raiz(manifesto=None):
    """Raiz temporaria com o que a imagem traz (esquema, catalogo, politicas) e o que o instalador entrega."""
    raiz = tempfile.mkdtemp(prefix="beta-fb-teste-")
    for origem, rel in ((ESQUEMA_INST, fb.ESQUEMA), (CATALOGO, fb.CATALOGO)):
        d = Path(raiz, rel)
        d.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(origem, d)
    shutil.copytree(POLITICAS, Path(raiz, "usr/share/estacao-beta/politicas"), ignore=shutil.ignore_patterns("testes", "__pycache__"))
    d = Path(raiz, fb.MANIFESTO)
    d.parent.mkdir(parents=True, exist_ok=True)
    d.write_text(json.dumps(manifesto or json.loads(EXEMPLO.read_text()), indent=2, sort_keys=True))
    selar(raiz)
    return raiz


def rodar(raiz, *extra):
    return subprocess.run([sys.executable, str(SCRIPT), "--raiz", raiz, "--agora", AGORA, *extra], capture_output=True, text=True)


def modo(raiz, rel):
    return stat.S_IMODE(os.stat(Path(raiz, rel)).st_mode)


class Base(unittest.TestCase):
    def setUp(self):
        self.raiz = montar_raiz()
        self.addCleanup(shutil.rmtree, self.raiz, True)
        self.m = json.loads(Path(self.raiz, fb.MANIFESTO).read_text())

    def recusado(self, r, trecho):
        self.assertEqual(r.returncode, 1, r.stdout + r.stderr)
        self.assertIn(trecho, r.stderr)
        self.assertFalse(Path(self.raiz, fb.CONCLUIDO).exists())
        self.assertFalse(Path(self.raiz, fb.PERFIL).exists())
        self.assertFalse(Path(self.raiz, "etc/usbguard").exists(), "recusou mas aplicou a politica")
        motivo = json.loads(Path(self.raiz, fb.RECUSADO).read_text())
        self.assertIn(trecho, motivo["motivo"])


class TestCaminhoFeliz(Base):
    def test_aplica_politica_grava_perfil_e_marca_concluido(self):
        r = rodar(self.raiz)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        perfil = json.loads(Path(self.raiz, fb.PERFIL).read_text())
        esquema = json.loads((FB / "beta.inventario.perfil.v1.schema.json").read_text())
        jsonschema.Draft202012Validator(esquema).validate(perfil)
        self.assertEqual(perfil["perfil"], self.m["configuracao"]["perfil"]["id"])
        self.assertEqual(perfil["hash_configuracao"], self.m["hash_configuracao"])
        self.assertEqual(perfil["gravado_em"], AGORA)
        self.assertTrue(perfil["politica_aplicada"])
        self.assertNotIn("serial", json.dumps(perfil).lower())
        # politica da edicao aplicada, com os modos do instalar.sh
        self.assertTrue(Path(self.raiz, "etc/chromium/policies/managed/50-edicao.json").exists())
        self.assertTrue(Path(self.raiz, "etc/polkit-1/rules.d/50-beta-escolar.rules").exists())  # edicao escolar
        self.assertEqual(modo(self.raiz, "etc/usbguard/usbguard-daemon.conf"), 0o600)
        self.assertEqual(modo(self.raiz, "etc/sudoers.d/10-beta-ti"), 0o440)
        self.assertEqual(modo(self.raiz, "etc/chromium/policies/managed/50-edicao.json"), 0o644)
        self.assertEqual(modo(self.raiz, fb.PERFIL), 0o644)
        self.assertFalse(list(Path(self.raiz, "var/tmp").glob("beta-firstboot.*")), "sobrou raiz de preparo")
        self.assertFalse(list(Path(self.raiz).rglob("*.beta-novo")))

    def test_workstation_repassa_perfil_ao_instalar_sh(self):
        # perfil engenharia-cad: Workstation sem namespaces de usuario; desenvolvimento: com namespaces, auditoria e /srv/dev
        sys.path.insert(0, str(RAIZ / "estacao" / "instalador" / "decisao" / "testes"))
        import sinteticos as S
        from _comum import planejar
        casos = (("engenharia-cad", S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_NVIDIA,)), False),
                 ("desenvolvimento", S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_INTEL,)), True))
        for perfil, sonda, dev in casos:
            with self.subTest(perfil):
                m = planejar(sonda, perfil, base="fedora-bootc")
                self.assertEqual(m["configuracao"]["edicao"], "workstation")
                raiz = montar_raiz(m)
                self.addCleanup(shutil.rmtree, raiz, True)
                r = rodar(raiz)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertEqual(Path(raiz, "etc/estacao-beta/perfil").read_text().strip(), perfil)
                self.assertEqual(Path(raiz, "etc/audit/rules.d/50-beta-userns.rules").exists(), dev)
                self.assertEqual(Path(raiz, "etc/systemd/system/srv-dev.mount").exists(), dev)
                self.assertEqual(json.loads(Path(raiz, fb.PERFIL).read_text())["edicao"], "workstation")

    def test_escolar_repassa_perfil_ao_instalar_sh(self):
        # professor e secretaria saem com as travas da Comum (sem sessao descartavel); aluno mantem as de aluno
        sys.path.insert(0, str(RAIZ / "estacao" / "instalador" / "decisao" / "testes"))
        import sinteticos as S
        from _comum import planejar
        casos = (("escola", True), ("escola-professor", False), ("escola-secretaria", False))
        for perfil, aluno in casos:
            with self.subTest(perfil):
                m = planejar(S.maquina(ram_mb=15800, nivel=3), perfil)
                c = m["configuracao"]
                c["edicao"] = "escolar"  # o catalogo prefere a Comum para a secretaria; aqui a TI a poe na Escolar
                c["politica"] = {"edicao": "escolar", "desktop": c["edicao_desktop"]}
                m["hash_configuracao"] = hashlib.sha256(json_canonico(c)).hexdigest()
                raiz = montar_raiz(m)
                self.addCleanup(shutil.rmtree, raiz, True)
                r = rodar(raiz)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
                self.assertIn("perfil=%s" % perfil, r.stdout)
                self.assertEqual(Path(raiz, "usr/libexec/beta/aluno-home").exists(), aluno)

    def test_workstation_com_desktop_lite_e_recusada(self):
        self.m["configuracao"]["edicao"] = "workstation"
        self.m["configuracao"]["politica"] = {"edicao": "workstation", "desktop": self.m["configuracao"]["edicao_desktop"]}
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "workstation exige edicao_desktop comum")

    def test_roda_uma_vez(self):
        self.assertEqual(rodar(self.raiz).returncode, 0)
        Path(self.raiz, "etc/chromium/policies/managed/50-edicao.json").write_text("{}")  # mudanca local
        r = rodar(self.raiz)
        self.assertEqual(r.returncode, 0)
        self.assertIn("ja concluido", r.stdout)
        self.assertEqual(Path(self.raiz, "etc/chromium/policies/managed/50-edicao.json").read_text(), "{}")

    def test_usr_somente_leitura_vira_pendencia_da_imagem(self):
        """Num bootc /usr e somente leitura: o arquivo de /usr nao e gravado e fica listado."""
        usr = Path(self.raiz, "usr/share/polkit-1/actions")
        usr.mkdir(parents=True)
        os.chmod(usr, 0o555)
        self.addCleanup(os.chmod, usr, 0o755)
        if os.geteuid() == 0:
            self.skipTest("root ignora permissao de diretorio")
        r = rodar(self.raiz)
        self.assertEqual(r.returncode, 0, r.stderr)
        feito = json.loads(Path(self.raiz, fb.CONCLUIDO).read_text())
        self.assertEqual(feito["politica"]["usr_pendente_na_imagem"], ["/usr/share/polkit-1/actions/org.estacaobeta.policy"])

    def test_sem_politica_so_valida_e_grava_perfil(self):
        r = rodar(self.raiz, "--sem-politica")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertFalse(json.loads(Path(self.raiz, fb.PERFIL).read_text())["politica_aplicada"])
        self.assertFalse(Path(self.raiz, "etc/usbguard").exists())


class TestRecusas(Base):
    def test_sem_manifesto_nao_faz_nada(self):
        Path(self.raiz, fb.MANIFESTO).unlink()
        r = rodar(self.raiz)
        self.assertEqual(r.returncode, 2)
        self.assertFalse(Path(self.raiz, fb.CONCLUIDO).exists())

    def test_sem_selo(self):
        Path(self.raiz, fb.SELO).unlink()
        self.recusado(rodar(self.raiz), "selo")

    def test_configuracao_alterada_sem_refazer_nada(self):
        self.m["configuracao"]["modulos"].append("token-icp")
        regravar(self.raiz, self.m)
        self.recusado(rodar(self.raiz), "selo sha256")

    def test_configuracao_alterada_com_selo_refeito_cai_no_hash(self):
        self.m["configuracao"]["edicao"] = "lite"
        regravar(self.raiz, self.m, refazer_selo=True)
        self.recusado(rodar(self.raiz), "hash_configuracao nao confere")

    def test_origem_alterada_cai_no_selo(self):
        """`origem` fica fora do hash_configuracao; so o selo do arquivo pega essa mudanca."""
        self.m["origem"]["operador"] = "ti-pin"
        regravar(self.raiz, self.m)
        self.recusado(rodar(self.raiz), "selo sha256")

    def test_hash_refeito_sem_refazer_selo(self):
        self.m["configuracao"]["modulos"].append("token-icp")
        regravar(self.raiz, self.m, refazer_hash=True)
        self.recusado(rodar(self.raiz), "selo sha256")

    def test_hash_e_selo_refeitos_com_perfil_inexistente_cai_no_catalogo(self):
        self.m["configuracao"]["perfil"]["id"] = "perfil-que-nao-existe"
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "perfil 'perfil-que-nao-existe' nao existe no catalogo")

    def test_modulo_inexistente_no_catalogo(self):
        self.m["configuracao"]["modulos"] = sorted(self.m["configuracao"]["modulos"] + ["modulo-falso"])
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "modulo 'modulo-falso'")

    def test_perfil_diferente_do_catalogo(self):
        self.m["configuracao"]["perfil"]["ram_min_gb"] = 1
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "ram_min_gb")

    def test_esquema_propriedade_extra(self):
        self.m["configuracao"]["senha"] = "x"
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "esquema:")

    def test_catalogo_da_imagem_mudou(self):
        p = Path(self.raiz, fb.CATALOGO)
        p.write_text(p.read_text() + "\n# alterado\n")
        self.recusado(rodar(self.raiz), "catalogo da imagem mudou")

    def test_bloqueio_no_manifesto(self):
        self.m["configuracao"]["avisos"].append({"codigo": "disco_pequeno", "gravidade": "bloqueio", "mensagem": "x"})
        regravar(self.raiz, self.m, refazer_hash=True, refazer_selo=True)
        self.recusado(rodar(self.raiz), "bloqueio")

    def test_assinado_sem_verificador_e_recusado(self):
        self.m["assinatura"].update({"estado": "assinado", "valor": "AAAA"})
        regravar(self.raiz, self.m, refazer_selo=True)
        self.recusado(rodar(self.raiz), "assinado")

    def test_json_invalido(self):
        Path(self.raiz, fb.MANIFESTO).write_text("{nao e json")
        selar(self.raiz)
        self.recusado(rodar(self.raiz), "JSON")

    def test_depois_de_recusar_corrigir_e_rodar_conclui(self):
        self.m["configuracao"]["modulos"].append("token-icp")
        regravar(self.raiz, self.m)
        self.assertEqual(rodar(self.raiz).returncode, 1)
        shutil.copyfile(EXEMPLO, Path(self.raiz, fb.MANIFESTO))
        selar(self.raiz)
        self.assertEqual(rodar(self.raiz).returncode, 0)
        self.assertFalse(Path(self.raiz, fb.RECUSADO).exists())


class TestValidadorPequeno(unittest.TestCase):
    """O validador do firstboot tem de decidir como o jsonschema nos defeitos que importam."""

    def mutacoes(self, m):
        """Gera (descricao, manifesto) apagando cada chave, trocando cada folha e acrescentando chaves."""
        def caminhos(o, p=()):
            if isinstance(o, dict):
                for k, v in o.items():
                    yield p + (k,)
                    yield from caminhos(v, p + (k,))
            elif isinstance(o, list):
                for i, v in enumerate(o):
                    yield from caminhos(v, p + (i,))
        def no(o, p):
            for k in p[:-1]:
                o = o[k]
            return o
        for p in list(caminhos(m)):
            x = copy.deepcopy(m)
            del no(x, p)[p[-1]]
            yield "apagar %s" % (p,), x
            for novo in (None, 7, "", "zzz", [], {}, True, -1, 999, "A" * 64):
                x = copy.deepcopy(m)
                no(x, p)[p[-1]] = novo
                yield "trocar %s por %r" % (p, novo), x
            if isinstance(no(m, p)[p[-1]], dict):
                x = copy.deepcopy(m)
                no(x, p)[p[-1]]["extra"] = 1
                yield "extra em %s" % (p,), x

    def test_mesmo_veredito_do_jsonschema(self):
        esquema = json.loads(ESQUEMA_INST.read_text())
        v = jsonschema.Draft202012Validator(esquema)
        base = json.loads(EXEMPLO.read_text())
        # caso com dhcp_opcao e edicao_forcada preenchidos tambem
        outro = copy.deepcopy(base)
        outro["origem"]["dhcp_opcao"] = 224
        outro["origem"]["edicao_forcada"] = {"de": "lite", "para": "comum", "justificativa": "teste"}
        n = 0
        for b in (base, outro):
            self.assertEqual(fb.validar_esquema(b, esquema), [])
            for desc, x in self.mutacoes(b):
                esperado = not v.is_valid(x)
                obtido = bool(fb.validar_esquema(x, esquema))
                self.assertEqual(obtido, esperado, desc)
                n += 1
        self.assertGreater(n, 500)

    def test_palavra_nao_suportada_falha_alto(self):
        with self.assertRaises(ValueError):
            fb.validar_esquema({}, {"patternProperties": {}})


if __name__ == "__main__":
    unittest.main()
