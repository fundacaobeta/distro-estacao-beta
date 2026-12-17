import sys, unittest
from pathlib import Path
AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent / "render"))
import render_identidade as r  # noqa: E402
import compor  # noqa: E402
from comum import Contexto, ErroRender  # noqa: E402

TENANT = r.RAIZ / "config" / "tenants" / "exemplo-betim"


def ctx():
    return Contexto(compor.compor_tenant(TENANT, compor.raiz_config() / "nucleo"))


class T(unittest.TestCase):
    def test_deterministico(self):
        self.assertEqual(r.renderizar(ctx()), r.renderizar(ctx()))

    def test_sssd(self):
        s = r.renderizar(ctx())["etc/sssd/sssd.conf"].decode()
        self.assertIn("offline_credentials_expiration = 14", s)
        self.assertIn("krb5_realm = AD.BETIM-EXEMPLO.MG.GOV.BR", s)
        self.assertIn("use_fully_qualified_names = False", s)
        self.assertIn("enumerate = False", s)
        self.assertIn("simple_allow_groups = Servidores, TI-Prefeitura, beta-admin-tenant", s)

    def test_sudo_so_ti_e_suporte(self):
        linhas = [l for l in r.renderizar(ctx())["etc/sudoers.d/beta"].decode().splitlines() if l.startswith("%")]
        self.assertEqual(sorted(l.split()[0] for l in linhas), ["%TI-Prefeitura", "%beta-suporte", "%beta-ti"])
        self.assertNotIn("beta-servidor", "".join(linhas))

    def test_perfis(self):
        self.assertIn("sec-saude\tsaude\tsaude\n", r.renderizar(ctx())["etc/beta/perfis-por-grupo.tsv"].decode())

    def test_provedor_sem_renderizador_falha(self):
        c = ctx(); c.orgao["identidade"]["maquina"]["provedor"] = "openldap"
        with self.assertRaises(ErroRender):
            r.renderizar(c)

    def test_papel_invalido_falha(self):
        c = ctx(); c.orgao["identidade"]["mapeamento_grupos"]["root"] = ["X"]
        with self.assertRaises(ErroRender):
            r.renderizar(c)


if __name__ == "__main__":
    unittest.main()
