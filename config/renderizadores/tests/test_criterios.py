"""Criterios de aceite de identidade/* e de gestao/configuracao-como-codigo que o renderizador permite provar sem VM, sem Keycloak e sem rede.

Nenhum destes testes sobe servidor de domino, Keycloak ou estacao: eles provam o que o codigo gerado declara.
"""
import json
import re
import shutil
import tempfile
import unittest
from pathlib import Path

import _util
import compor
import identidade
import keycloak
import renderizar
import validar
from comum import Contexto

CLAIMS_DO_CONTRATO = {"beta_tenant", "beta_secretaria", "groups"}   # os demais (sub, preferred_username, email, name) vem dos escopos padrao do Keycloak


def realm_de(dir_tenant):
    comp = _util.compor_exemplo(dir_tenant)
    return keycloak.realm(Contexto(comp)), comp


def copia_com_outro_orgao():
    """Segundo tenant de teste: o exemplo com ibge, dominio e realm trocados."""
    tmp = tempfile.TemporaryDirectory()
    raiz = Path(tmp.name) / "outro"
    shutil.copytree(_util.EXEMPLO, raiz)
    for arq in raiz.rglob("*"):
        if arq.is_file() and arq.suffix in (".yaml", ".lock"):
            t = arq.read_text(encoding="utf-8")
            t = (t.replace("3106705", "3550308").replace("betim-exemplo", "outra-exemplo").replace("BETIM-EXEMPLO", "OUTRA-EXEMPLO"))
            arq.write_text(t, encoding="utf-8")
    return tmp, raiz


class TestRealms(unittest.TestCase):
    # CA4 identidade/servidor-de-identidade (parcial)
    # Parcial: a spec pede dois realms no Keycloak e que um usuario do realm A nao autentique no B. Sem
    # Keycloak aqui, o teste prova o que a configuracao gerada decide: dois realms distintos, com clientes,
    # redirecionamentos e claim `beta_tenant` de cada um, sem nenhuma referencia ao outro.
    def test_dois_tenants_geram_realms_sem_referencia_cruzada(self):
        tmp, outro = copia_com_outro_orgao()
        self.addCleanup(tmp.cleanup)
        a, _ = realm_de(_util.EXEMPLO)
        b, _ = realm_de(outro)
        self.assertEqual((a["realm"], b["realm"]), ("beta-3106705", "beta-3550308"))
        ta, tb = json.dumps(a), json.dumps(b)
        self.assertNotIn("3550308", ta)
        self.assertNotIn("outra-exemplo", ta)
        self.assertNotIn("3106705", tb)
        self.assertNotIn("betim-exemplo", tb)
        for doc, nome in ((a, "beta-3106705"), (b, "beta-3550308")):
            for c in doc["clients"]:
                claim = {m["name"]: m for m in c["protocolMappers"]}["beta_tenant"]
                self.assertEqual(claim["config"]["claim.value"], nome, c["clientId"])
                self.assertTrue(all(u.startswith("https://") for u in c["redirectUris"]))
        # os segredos de cliente vem de variaveis de ambiente por tenant e por cliente, e nao se repetem entre tenants
        self.assertTrue(set(keycloak.variaveis_usadas(a)) == set(keycloak.variaveis_usadas(b)))
        self.assertEqual(len({c["secret"] for c in a["clients"]}), len(a["clients"]))


class TestClaims(unittest.TestCase):
    # CA5 identidade/servidor-de-identidade (parcial)
    # Parcial: sem Keycloak nao ha token emitido. O teste prova que todo cliente mapeia exatamente os tres
    # claims proprios do contrato (os quatro padrao vem dos escopos default do Keycloak), que nenhum mapeador
    # nem atributo do realm carrega CPF, e que o contrato de claims da spec esta refletido no plano.
    def test_clientes_mapeiam_so_os_claims_do_contrato_e_nenhum_cpf(self):
        r, _ = realm_de(_util.EXEMPLO)
        self.assertTrue(r["clients"])
        for c in r["clients"]:
            nomes = {m["config"]["claim.name"] for m in c["protocolMappers"]}
            self.assertEqual(nomes, CLAIMS_DO_CONTRATO, c["clientId"])
            for m in c["protocolMappers"]:
                for k in ("id.token.claim", "access.token.claim", "userinfo.token.claim"):
                    self.assertEqual(m["config"][k], "true")
        bruto = json.dumps(r, ensure_ascii=False).lower()
        for proibido in ("cpf", "nascimento", "telefone", "birthdate"):
            self.assertNotIn(proibido, bruto)
        atributos = [m["config"].get("user.attribute") for c in r["clients"] for m in c["protocolMappers"]]
        self.assertEqual({a for a in atributos if a}, {"beta_secretaria"})
        plano = (Path(_util.CONFIG).parent / "docs/specs/identidade/servidor-de-identidade/plan.md").read_text(encoding="utf-8")
        tabela = plano.split("### 3.4")[1].split("###")[0]
        for claim in ("sub", "preferred_username", "email", "name", "beta_tenant", "beta_secretaria", "groups"):
            self.assertIn("`%s`" % claim, tabela)


class TestRealmReproduzivelSemSegredo(unittest.TestCase):
    # CA8 identidade/servidor-de-identidade (parcial)
    # Parcial: sem OpenTofu e sem Keycloak nao se destroi e recria o servidor. O teste prova as duas
    # propriedades que tornam isso possivel: o realm e gerado com os mesmos bytes a cada execucao, e
    # a varredura de segredos do repositorio (a do proprio validador, no lugar do gitleaks) nao acha nada no
    # realm gerado nem nos arquivos do tenant.
    def test_realm_igual_a_cada_geracao_e_sem_segredo(self):
        a = _util.renderizar_exemplo()
        b = _util.renderizar_exemplo()
        nome = "keycloak/realm-beta-3106705.json"
        self.assertEqual(a[nome], b[nome])
        self.assertEqual(validar.varrer_texto(a[nome].decode(), nome), [])
        for arq in sorted(_util.EXEMPLO.rglob("*")):
            if arq.is_file():
                self.assertEqual(validar.varrer_texto(arq.read_text(encoding="utf-8"), str(arq.relative_to(_util.EXEMPLO))), [], arq)
        # a varredura acha o que deve achar
        self.assertTrue(validar.varrer_texto('{"secret": "AKIAABCDEFGHIJKLMNOP"}', "x.json"))
        # segredos do cliente so por variavel de ambiente
        for c in json.loads(a[nome])["clients"]:
            self.assertRegex(c["secret"], r"^\$\(env:BETA_[A-Z0-9_]+\)$")


def sssd_com(dias):
    comp = _util.compor_exemplo()
    ident = comp.orgao["identidade"]
    ident["cache_offline_dias"] = dias
    ident["maquina"].pop("cache_offline_dias", None)
    return identidade.renderizar(Contexto(comp))["etc/sssd/sssd.conf"].decode()


class TestIdentidadeNaEstacao(unittest.TestCase):
    # CA4 identidade/identidade-na-estacao (parcial)
    # Parcial: a expiracao do cache e o bloqueio de conta desativada acontecem no SSSD e no servidor.
    # O teste prova a parte do produto: `cache_offline_dias` vira `offline_credentials_expiration`
    # (1 dia no teste), o cache de credenciais fica ligado e valor invalido e recusado.
    def test_cache_offline_dias_chega_ao_sssd(self):
        s = sssd_com(1)
        self.assertRegex(s, r"(?m)^offline_credentials_expiration = 1$")
        self.assertRegex(s, r"(?m)^cache_credentials = True$")
        self.assertRegex(sssd_com(14), r"(?m)^offline_credentials_expiration = 14$")
        from comum import ErroRender
        with self.assertRaises(ErroRender):
            sssd_com(-1)

    # CA5 identidade/identidade-na-estacao (parcial)
    # Parcial: sem VM nao se roda `sudo` de verdade nem se muda o usuario de grupo. O teste interpreta o
    # sudoers gerado para quem esta em cada grupo e prova que o perfil de navegador sai da tabela
    # grupo -> secretaria -> perfil, com politica de navegador diferente por secretaria, no mesmo pacote.
    def test_sudo_so_para_beta_ti_e_o_perfil_do_navegador_segue_o_grupo(self):
        arq = _util.renderizar_exemplo()
        regras = [l.split()[0][1:].replace("\\ ", " ") for l in arq["etc/sudoers.d/beta"].decode().splitlines() if l.startswith("%")]

        def tem_sudo(grupos):
            return any(g in regras for g in grupos)
        self.assertTrue(tem_sudo({"beta-ti"}))
        self.assertTrue(tem_sudo({"TI-Prefeitura"}))     # grupo nativo mapeado para beta-ti
        self.assertFalse(tem_sudo({"beta-servidor"}))
        self.assertFalse(tem_sudo({"Servidores"}))        # grupo nativo mapeado para beta-servidor
        self.assertFalse(tem_sudo({"sec-saude"}))

        mapa = {}
        for linha in arq["etc/beta/perfis-por-grupo.tsv"].decode().splitlines():
            g, secretaria, perfil = linha.split("\t")
            mapa[g] = (secretaria, perfil)
        self.assertEqual(mapa["sec-saude"][0], "saude")
        self.assertEqual(mapa["sec-educacao"][0], "educacao")
        self.assertNotEqual(mapa["sec-saude"], mapa["sec-educacao"])
        # o mesmo pacote traz a politica de navegador de cada secretaria, e elas diferem
        saude = json.loads(arq["chromium/saude/navegador.origem.json"])
        educ = json.loads(arq["chromium/educacao/navegador.origem.json"])
        self.assertNotEqual(saude, educ)
        self.assertEqual((saude["edicao"], educ["edicao"]), ("comum", "escolar"))

    # CA7 identidade/identidade-na-estacao (parcial)
    # Parcial: criar o home e abrir um compartilhamento SMB sem senha exigem VM com o dominio. O teste prova
    # a configuracao do home: o pam-config cria o diretorio no primeiro login com umask 0077 (modo 0700) e
    # o SSSD aponta o home para /home/%u.
    def test_home_no_primeiro_login_com_modo_0700(self):
        arq = _util.renderizar_exemplo()
        pam = arq["usr/share/pam-configs/beta-mkhomedir"].decode()
        m = re.search(r"pam_mkhomedir\.so umask=(\d+)", pam)
        self.assertTrue(m, pam)
        self.assertEqual(0o777 & ~int(m.group(1), 8), 0o700)
        self.assertIn("Default: yes", pam)
        self.assertIn("Session-Type: Additional", pam)
        self.assertIn("fallback_homedir = /home/%u", arq["etc/sssd/sssd.conf"].decode())
        self.assertEqual(json.loads(arq["modos.json"])["etc/sssd/sssd.conf"], "0600")


if __name__ == "__main__":
    unittest.main()
