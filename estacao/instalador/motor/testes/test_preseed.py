"""preseed.py: gerado do manifesto, chaves conferidas contra o exemplo oficial do Debian 13 (trixie)."""
import base64
import hashlib
import json
import re
import subprocess
import sys
import unittest
from pathlib import Path

MOTOR = Path(__file__).resolve().parents[1]
RAIZ = MOTOR.parents[2]
sys.path.insert(0, str(MOTOR))
sys.path.insert(0, str(RAIZ / "estacao" / "instalador" / "decisao" / "testes"))
import preseed as P  # noqa: E402
import sinteticos as S  # noqa: E402
from _comum import planejar  # noqa: E402


def manifesto_debian(perfil="administrativo", ram_mb=1900, nivel=2, **kw):
    """Por padrao 1,9 GB medidos (2 GB nominais): edicao Lite, desktop xfce."""
    return (json.dumps(planejar(S.maquina(ram_mb=ram_mb, nivel=nivel), perfil, base="debian", **kw), indent=2, sort_keys=True) + "\n").encode()


class TestWorkstation(unittest.TestCase):
    def test_workstation_usa_o_desktop_da_comum_e_anuncia_o_perfil(self):
        m = planejar(S.maquina(ram_mb=15800, nivel=3, gpus=(S.GPU_NVIDIA,)), "engenharia-cad", base="debian")
        self.assertEqual(m["configuracao"]["edicao"], "workstation")
        txt = P.gerar((json.dumps(m, indent=2, sort_keys=True) + "\n").encode())
        self.assertIn("edicao=workstation desktop=comum", txt)
        self.assertIn("instalar.sh --edicao workstation --perfil engenharia-cad", txt)
        self.assertIn("tasksel/first multiselect standard, kde-desktop", txt)
        # as chaves continuam todas na lista oficial
        oficiais = P.chaves_oficiais()
        for _, chave, _, _ in P.linhas_de_chave(txt):
            self.assertIn(chave, oficiais)


class TestChavesOficiais(unittest.TestCase):
    def setUp(self):
        self.txt = P.gerar(manifesto_debian(), disco="/dev/sda", repo_apt="https://apt.exemplo.invalid/debian trixie main",
                           ti_usuario="ti-beta", ti_senha_crypt="$6$sal$hashdeexemplo")
        self.oficiais = P.chaves_oficiais()

    def test_lista_oficial_tem_origem_e_tamanho(self):
        cab = P.CHAVES.read_text().splitlines()[:3]
        self.assertIn("www.debian.org/releases/trixie/example-preseed.txt", cab[1])
        self.assertRegex(cab[2], r"[0-9a-f]{64}")
        self.assertGreater(len(self.oficiais), 100)
        for chave in ("preseed/late_command", "partman-auto/disk", "tasksel/first", "time/zone"):
            self.assertIn(chave, self.oficiais)

    def test_toda_chave_e_tipo_do_preseed_estao_na_documentacao(self):
        for dono, chave, tipo, valor in P.linhas_de_chave(self.txt):
            with self.subTest(chave):
                self.assertIn(chave, self.oficiais, "chave fora da documentacao oficial: " + chave)
                dono_doc, tipos = self.oficiais[chave]
                self.assertEqual(dono, dono_doc)
                self.assertIn(tipo, tipos, "tipo %s de %s difere do documentado %s" % (tipo, chave, tipos))

    def test_cabecalho_e_sem_segredo(self):
        self.assertTrue(self.txt.startswith("#_preseed_V1\n"))
        self.assertNotRegex(self.txt, r"(?i)password\s+(?!\$)\S")  # so passwd .../user-password-crypted com hash
        self.assertNotIn("r00tme", self.txt)

    def test_valores_booleanos_e_selects_validos(self):
        for _, chave, tipo, valor in P.linhas_de_chave(self.txt):
            if tipo == "boolean":
                self.assertIn(valor, ("true", "false"), chave)
        itens = {c: v for _, c, _, v in P.linhas_de_chave(self.txt)}
        self.assertEqual(itens["debian-installer/locale"], "pt_BR.UTF-8")
        self.assertEqual(itens["partman-auto/disk"], "/dev/sda")
        self.assertEqual(itens["passwd/root-login"], "false")
        self.assertEqual(itens["tasksel/first"], "standard, xfce-desktop")


class TestConteudoDoManifesto(unittest.TestCase):
    def test_late_command_entrega_os_bytes_do_manifesto_e_o_selo(self):
        bruto = manifesto_debian()
        txt = P.gerar(bruto)
        itens = {c: v for _, c, _, v in P.linhas_de_chave(txt)}
        cmd = itens["preseed/late_command"]
        b64 = re.search(r"echo ([A-Za-z0-9+/=]+) \| base64 -d > /etc/estacao-beta/instalacao.json", cmd).group(1)
        self.assertEqual(base64.b64decode(b64), bruto)
        selo = re.search(r"echo ([0-9a-f]{64})  instalacao.json > /etc/estacao-beta/instalacao.sha256", cmd).group(1)
        self.assertEqual(selo, hashlib.sha256(bruto).hexdigest())
        self.assertIn("chmod 0644 /etc/estacao-beta/instalacao.json", cmd)

    def test_edicao_define_o_desktop(self):
        self.assertEqual(json.loads(manifesto_debian())["configuracao"]["edicao_desktop"], "lite")
        self.assertIn("standard, xfce-desktop", P.gerar(manifesto_debian()))
        comum = manifesto_debian(ram_mb=15800, nivel=3)
        self.assertEqual(json.loads(comum)["configuracao"]["edicao_desktop"], "comum")
        self.assertIn("standard, kde-desktop", P.gerar(comum))

    def test_perfil_e_hash_no_cabecalho(self):
        m = json.loads(manifesto_debian())
        txt = P.gerar(manifesto_debian())
        self.assertIn("hash_configuracao=" + m["hash_configuracao"], txt)

    def test_sem_disco_nao_escolhe_disco(self):
        txt = P.gerar(manifesto_debian())
        self.assertNotIn("partman-auto/disk", [c for _, c, _, _ in P.linhas_de_chave(txt)])
        self.assertIn("grub-installer/bootdev string default", txt)

    def test_sem_conta_da_ti_nao_cria_usuario(self):
        itens = {c: v for _, c, _, v in P.linhas_de_chave(P.gerar(manifesto_debian()))}
        self.assertEqual(itens["passwd/make-user"], "false")
        self.assertNotIn("passwd/user-password-crypted", itens)

    def test_dominio_vem_do_endpoint(self):
        itens = {c: v for _, c, _, v in P.linhas_de_chave(P.gerar(manifesto_debian()))}
        self.assertEqual(itens["netcfg/get_domain"], "betim-exemplo.mg.gov.br")


class TestRecusas(unittest.TestCase):
    def test_base_bootc_nao_gera_preseed(self):
        m = planejar(S.maquina(ram_mb=3900), "administrativo", base="fedora-bootc")
        with self.assertRaises(P.ErroPreseed):
            P.gerar(json.dumps(m).encode())

    def test_bloqueio_nao_gera_preseed(self):
        m = planejar(S.maquina(ram_mb=900), "portaria", base="debian")
        with self.assertRaises(P.ErroPreseed):
            P.gerar(json.dumps(m).encode())

    def test_entradas_perigosas(self):
        b = manifesto_debian()
        for kw in ({"disco": "/dev/sda; rm -rf /"}, {"disco": "sda"}, {"hostname": "a b"}, {"espelho": "x;y"},
                   {"repo_apt": "http://sem-tls.exemplo.invalid/debian trixie main"},
                   {"ti_usuario": "ti", "ti_senha_crypt": "senha-em-texto-puro"}, {"ti_usuario": "ti"}):
            with self.subTest(kw), self.assertRaises(P.ErroPreseed):
                P.gerar(b, **kw)

    def test_senha_so_por_variavel_de_ambiente(self):
        r = subprocess.run([sys.executable, str(MOTOR / "preseed.py"), "/dev/null", "--ti-usuario", "ti"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 1)


class TestNaoVerificado(unittest.TestCase):
    def test_o_que_nao_foi_conferido_esta_marcado(self):
        txt = P.gerar(manifesto_debian(), repo_apt="https://apt.exemplo.invalid/debian trixie main")
        self.assertIn("(nao verificado)", txt)  # nome da tarefa do tasksel e o pacote estacao-beta-firstboot


if __name__ == "__main__":
    unittest.main()
