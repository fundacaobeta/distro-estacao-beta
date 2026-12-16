import unittest

import _util  # noqa: F401
import gerar_pacote as gp

DATA = "2026-01-15T12:00:00Z"


class PacoteComRenderizados(unittest.TestCase):
    def setUp(self):
        self.t = _util.TenantTemporario()
        self.addCleanup(self.t.limpar)
        self.saida = self.t.raiz.parent / "saida"

    def gerar(self, nome, **kw):
        return gp.gerar(self.t.raiz, _util.NUCLEO, self.saida / nome, data_emissao=DATA, **kw)

    def test_padrao_nao_inclui_renderizados(self):
        r = self.gerar("a")
        m = gp.verificar(self.saida / "a" / f"pacote-{r['hash']}.{r['formato']}")
        self.assertFalse([n for n in m["arquivos"] if n.startswith("renderizados/")])

    def test_com_renderizados_entram_no_manifesto_e_o_hash_e_estavel(self):
        a = self.gerar("a", com_renderizados=True)
        b = self.gerar("b", com_renderizados=True)
        self.assertEqual(a["hash"], b["hash"])
        m = gp.verificar(self.saida / "a" / f"pacote-{a['hash']}.{a['formato']}")
        nomes = set(m["arquivos"])
        for esperado in ("renderizados/keycloak/realm-beta-3106705.json",
                         "renderizados/opentofu/tenant.auto.tfvars.json",
                         "renderizados/perfis/saude.json",
                         "renderizados/chromium/saude/managed/10-identidade.json",
                         "renderizados/desktop/saude/dconf/db/beta.d/10-tenant"):
            self.assertIn(esperado, nomes)
        self.assertNotEqual(a["hash"], self.gerar("c")["hash"])


if __name__ == "__main__":
    unittest.main()
