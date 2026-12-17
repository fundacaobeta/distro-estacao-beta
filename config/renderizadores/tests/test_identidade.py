import unittest

import _util  # noqa: F401  (ajusta o sys.path)
import compor  # noqa: E402
import identidade as r  # noqa: E402
from comum import Contexto, ErroRender  # noqa: E402

TENANT = _util.EXEMPLO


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

    def test_correcoes_do_laboratorio(self):
        arq = r.renderizar(ctx())
        s = arq["etc/sssd/sssd.conf"].decode()
        self.assertNotIn("config_file_version", s)
        self.assertIn("sudo_provider = none", s)
        self.assertIn("services = nss, pam, ifp", s)
        # memcache fica no padrao do SSSD ate decisao do dono
        self.assertNotIn("memcache_size", s)
        self.assertIn("usr/share/pam-configs/beta-mkhomedir", arq)
        self.assertFalse([k for k in arq if k.startswith("etc/pam-configs")])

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
