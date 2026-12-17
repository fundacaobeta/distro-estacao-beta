import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import jsonschema

import _util
import keycloak
import renderizar
import tfvars
import validar
from comum import Contexto, ErroRender

PY = sys.executable
RENDER = Path(__file__).resolve().parents[1] / "renderizar.py"


class Base(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.arq = _util.renderizar_exemplo()

    def json(self, caminho):
        return json.loads(self.arq[caminho])


class Determinismo(unittest.TestCase):
    # CA4 gestao/configuracao-como-codigo
    def test_duas_execucoes_geram_os_mesmos_bytes(self):
        self.assertEqual(_util.renderizar_exemplo(), _util.renderizar_exemplo())

    def test_indice_confere_com_os_arquivos(self):
        arq = _util.renderizar_exemplo()
        ind = json.loads(arq["renderizados.json"])["arquivos"]
        import hashlib
        self.assertEqual(set(ind), set(arq) - {"renderizados.json"})
        for c, h in ind.items():
            self.assertEqual(hashlib.sha256(arq[c]).hexdigest(), h)

    def test_variavel_beta_do_ambiente_nao_muda_a_saida(self):
        import os
        antes = _util.renderizar_exemplo()
        os.environ["BETA_HOME_URL"] = "https://invasor.example/"
        try:
            depois = _util.renderizar_exemplo()
        finally:
            del os.environ["BETA_HOME_URL"]
        self.assertEqual(antes, depois)
        self.assertEqual(os.environ.get("BETA_HOME_URL"), None)


class Chromium(Base):
    def test_politicas_por_secretaria_com_dados_do_tenant(self):
        ident = self.json("chromium/saude/managed/10-identidade.json")
        self.assertIn("betim-exemplo.mg.gov.br", json.dumps(ident))
        origem = self.json("chromium/saude/navegador.origem.json")
        self.assertEqual(origem["edicao"], "comum")

    def test_edicao_vem_do_perfil_e_escolar_usa_lista_de_sites(self):
        self.assertEqual(self.json("chromium/educacao/navegador.origem.json")["edicao"], "escolar")
        lista = self.json("chromium/educacao/managed/50-edicao.json")["URLAllowlist"]
        self.assertIn("betim-exemplo.mg.gov.br", lista)   # `*.x` virou `x`
        self.assertIn("www.gov.br", lista)
        self.assertFalse([x for x in lista if x.startswith("*.")])

    def test_kerberos_aponta_para_o_dominio(self):
        rede = self.json("chromium/saude/managed/20-rede-e-privacidade.json")
        self.assertEqual(rede["AuthServerAllowlist"], "*.betim-exemplo.mg.gov.br")

    def test_tema_provisorio_gera_aviso(self):
        comp = _util.compor_exemplo()
        import comum, chromium
        ctx = comum.Contexto(comp)
        chromium.renderizar(ctx)
        self.assertTrue(any("tema" in a for a in ctx.avisos))


class Desktop(Base):
    def test_usb_bloqueado_desliga_automontagem(self):
        d = self.arq["desktop/saude/dconf/db/beta.d/10-tenant"].decode()
        self.assertIn("automount=false", d)
        self.assertIn("autorun-never=true", d)

    def test_toda_chave_do_dconf_esta_travada_e_nada_e_afrouxado(self):
        for sec in ("saude", "educacao", "administracao", "atendimento"):
            chaves = self.arq[f"desktop/{sec}/dconf/db/beta.d/10-tenant"].decode()
            locks = self.arq[f"desktop/{sec}/dconf/db/beta.d/locks/10-tenant"].decode().splitlines()
            grupo, achadas = None, []
            for linha in chaves.splitlines():
                if linha.startswith("["):
                    grupo = linha.strip("[]")
                elif "=" in linha and not linha.startswith("#"):
                    achadas.append(f"/{grupo}/{linha.split('=')[0]}")
                    self.assertNotIn("user-switching", linha)
                    self.assertFalse(linha.startswith("disable-") and linha.endswith("=false"), linha)
            self.assertEqual(achadas, [l for l in locks if l.startswith("/")])

    def test_perfil_publico_tranca_painel_e_ociosidade_menor(self):
        self.assertIn("CustomizePanel=NONE", self.arq["desktop/atendimento/xfce/kioskrc"].decode())
        self.assertIn("Timeout=5", self.arq["desktop/atendimento/kde/kscreenlockerrc"].decode())
        self.assertIn("CustomizePanel=%beta-ti", self.arq["desktop/administracao/xfce/kioskrc"].decode())

    def test_xml_e_kde_bem_formados(self):
        import xml.dom.minidom as md
        for sec in ("saude", "atendimento"):
            md.parseString(self.arq[f"desktop/{sec}/xfce/xfconf/xfce4-screensaver.xml"])
        import configparser
        cp = configparser.ConfigParser(interpolation=None)
        cp.optionxform = str
        cp.read_string(self.arq["desktop/saude/kde/kdeglobals"].decode())
        self.assertEqual(cp["KDE Action Restrictions][$i"]["action/switch_user"], "false")


class Keycloak(Base):
    def realm(self):
        return self.json("keycloak/realm-beta-3106705.json")

    def test_valida_contra_a_documentacao_oficial(self):
        self.assertEqual(keycloak.validar_realm(self.realm()), [])

    def test_o_validador_pega_propriedade_inventada_e_tipo_errado(self):
        r = self.realm()
        r["propriedadeInventada"] = 1
        r["clients"][0]["publicClient"] = "nao"
        erros = keycloak.validar_realm(r)
        self.assertTrue(any("propriedadeInventada" in e for e in erros), erros)
        self.assertTrue(any("publicClient" in e for e in erros), erros)

    def test_clientes_oidc_seguros(self):
        r = self.realm()
        ids = [c["clientId"] for c in r["clients"]]
        self.assertEqual(ids, ["beta-control", "beta-painel", "beta-portal", "app-glpi", "app-nextcloud"])
        for c in r["clients"]:
            self.assertEqual(c["attributes"]["pkce.code.challenge.method"], "S256")
            self.assertFalse(c["implicitFlowEnabled"])
            self.assertFalse(c["directAccessGrantsEnabled"])
            self.assertTrue(c["standardFlowEnabled"])
            for u in c["redirectUris"]:
                self.assertTrue(u.startswith("https://") and "*" not in u, u)

    def test_redirect_do_nextcloud_e_o_do_user_oidc(self):
        r = self.realm()
        uris = {c["clientId"]: c["redirectUris"] for c in r["clients"]}
        self.assertEqual(uris["app-nextcloud"], ["https://nextcloud.betim-exemplo.mg.gov.br/apps/user_oidc/code"])
        self.assertEqual(uris["app-glpi"], ["https://glpi.betim-exemplo.mg.gov.br/oauth2/callback"])
        self.assertEqual(uris["beta-portal"], ["https://portal.betim-exemplo.mg.gov.br/oauth2/callback"])

    def test_claims_e_papeis_do_contrato(self):
        r = self.realm()
        mapeadores = {m["name"]: m for m in r["clients"][0]["protocolMappers"]}
        self.assertEqual(mapeadores["beta_tenant"]["config"]["claim.value"], "beta-3106705")
        self.assertEqual(mapeadores["groups"]["config"]["full.path"], "false")
        self.assertEqual([x["name"] for x in r["roles"]["realm"]][:2], ["beta-servidor", "beta-gestor"])
        grupos = {g["name"] for g in r["groups"]}
        self.assertTrue({"sec-saude", "sec-educacao", "beta-ti", "org-gabinete"} <= grupos)

    def test_sessao_e_provedores(self):
        r = self.realm()
        self.assertEqual(r["ssoSessionIdleTimeout"], 30 * 60)
        self.assertEqual(r["ssoSessionMaxLifespan"], 8 * 3600)
        self.assertEqual({i["alias"] for i in r["identityProviders"]}, {"entra", "govbr"})
        ldap = r["components"]["org.keycloak.storage.UserStorageProvider"][0]
        self.assertTrue(ldap["config"]["connectionUrl"][0].startswith("ldaps://"))

    def test_fluxo_de_mfa_condicional_por_papel(self):
        r = self.realm()
        self.assertEqual(r["browserFlow"], "beta-navegador")
        fluxos = {f["alias"]: f for f in r["authenticationFlows"]}
        self.assertEqual(set(fluxos), {"beta-navegador", "beta-formularios", "beta-segundo-fator"})
        # Todo subfluxo referenciado existe; so o de topo e topLevel.
        for f in fluxos.values():
            for e in f["authenticationExecutions"]:
                if e.get("flowAlias"):
                    self.assertIn(e["flowAlias"], fluxos)
        self.assertEqual([f["alias"] for f in fluxos.values() if f["topLevel"]], ["beta-navegador"])
        self.assertEqual(r["authenticatorConfig"][0]["config"]["condUserRole"], "beta-mfa-obrigatorio")
        com_papel = {g["name"] for g in r["groups"] if g.get("realmRoles") == ["beta-mfa-obrigatorio"]}
        self.assertEqual(com_papel, {"beta-ti", "beta-admin-tenant", "beta-suporte", "org-gabinete"})
        self.assertIn("beta-mfa-obrigatorio", [x["name"] for x in r["roles"]["realm"]])

    def test_ldap_tem_mapeador_de_grupos_por_dn(self):
        ldap = self.realm()["components"]["org.keycloak.storage.UserStorageProvider"][0]
        mapas = {m["name"]: m for m in ldap["subComponents"]["org.keycloak.storage.ldap.mappers.LDAPStorageMapper"]}
        g = mapas["grupos"]["config"]
        self.assertEqual(g["membership.ldap.attribute"], ["member"])
        self.assertEqual(g["membership.attribute.type"], ["DN"])
        self.assertEqual(g["mode"], ["READ_ONLY"])
        self.assertIn("email", mapas)
        self.assertIn("username", mapas)

    def _ldap(self, comp=None):
        r = keycloak.realm(Contexto(comp or _util.compor_exemplo()))
        return r, r["components"]["org.keycloak.storage.UserStorageProvider"][0]

    @staticmethod
    def _mapas(ldap):
        return {m["name"]: m for m in ldap["subComponents"]["org.keycloak.storage.ldap.mappers.LDAPStorageMapper"]}

    def test_ldap_ad_tem_mapeador_de_username_sam_account_name(self):
        # Laboratorio de 17/12: sem este mapper, 14 de 14 usuarios falham ("null username").
        _, ldap = self._ldap()
        u = self._mapas(ldap)["username"]
        self.assertEqual(u["providerId"], "user-attribute-ldap-mapper")
        self.assertEqual(u["config"]["user.model.attribute"], ["username"])
        self.assertEqual(u["config"]["ldap.attribute"], ["sAMAccountName"])
        self.assertEqual(u["config"]["is.mandatory.in.ldap"], ["true"])
        self.assertEqual(ldap["config"]["vendor"], ["ad"])
        self.assertEqual(ldap["config"]["usernameLDAPAttribute"], ["sAMAccountName"])
        self.assertTrue({"email", "first name", "last name", "grupos"} <= set(self._mapas(ldap)))

    def test_username_por_tipo_de_diretorio(self):
        esperado = {"ucs": "sAMAccountName", "samba-ad": "sAMAccountName", "ad-existente": "sAMAccountName",
                    "openldap": "uid"}
        for prov, attr in esperado.items():
            comp = _util.compor_exemplo()
            comp.orgao["identidade"]["maquina"]["provedor"] = prov
            _, ldap = self._ldap(comp)
            self.assertEqual(self._mapas(ldap)["username"]["config"]["ldap.attribute"], [attr], prov)
            self.assertEqual(ldap["config"]["usernameLDAPAttribute"], [attr], prov)
            self.assertEqual(self.reps_ok(comp), [], prov)

    def reps_ok(self, comp):
        return keycloak.validar_realm(keycloak.realm(Contexto(comp)))

    def test_ldap_posix_usa_grupo_por_unique_member(self):
        comp = _util.compor_exemplo()
        comp.orgao["identidade"]["maquina"]["provedor"] = "openldap"
        _, ldap = self._ldap(comp)
        g = self._mapas(ldap)["grupos"]["config"]
        self.assertEqual(g["membership.ldap.attribute"], ["uniqueMember"])
        self.assertEqual(g["membership.attribute.type"], ["DN"])
        self.assertEqual(g["membership.user.ldap.attribute"], ["uid"])
        self.assertEqual(g["groups.dn"], ["ou=groups,dc=ad,dc=betim-exemplo,dc=mg,dc=gov,dc=br"])
        self.assertEqual(ldap["config"]["vendor"], ["other"])

    def test_provedor_sem_perfil_ldap_falha(self):
        comp = _util.compor_exemplo()
        comp.orgao["identidade"]["maquina"]["provedor"] = "freeipa"
        with self.assertRaises(ErroRender):
            self._ldap(comp)

    def test_mapeamento_de_grupos_vira_papel_no_keycloak(self):
        # TI-Prefeitura (grupo do orgao) -> papel beta-ti; Servidores -> beta-servidor.
        r, ldap = self._ldap()
        grupos = {g["name"]: g for g in r["groups"]}
        self.assertEqual(set(grupos["TI-Prefeitura"]["realmRoles"]), {"beta-ti", "beta-mfa-obrigatorio"})  # beta-ti exige MFA
        self.assertEqual(grupos["Servidores"]["realmRoles"], ["beta-servidor"])
        papeis = {p["name"] for p in r["roles"]["realm"]}
        for g in ("TI-Prefeitura", "Servidores"):
            self.assertLessEqual(set(grupos[g]["realmRoles"]), papeis)
        filtro = self._mapas(ldap)["grupos"]["config"]["groups.ldap.filter"][0]
        self.assertIn("(cn=TI-Prefeitura)", filtro)
        self.assertIn("(cn=Servidores)", filtro)
        self.assertIn("(cn=beta-*)", filtro)

    def test_grupo_nativo_com_caractere_de_filtro_ldap_e_recusado(self):
        for ruim in ("a)(cn=*", "x*", "a\\b", "a b"):
            comp = _util.compor_exemplo()
            comp.orgao["identidade"]["mapeamento_grupos"]["beta-ti"] = [ruim]
            with self.assertRaises(ErroRender, msg=ruim):
                self._ldap(comp)

    def test_grupo_nativo_igual_a_grupo_beta_e_recusado(self):
        comp = _util.compor_exemplo()
        comp.orgao["identidade"]["mapeamento_grupos"]["beta-ti"] = ["sec-saude"]
        with self.assertRaises(ErroRender):
            self._ldap(comp)

    def test_lista_de_variaveis_que_o_pipeline_deve_fornecer(self):
        v = self.json("keycloak/variaveis-de-ambiente.json")["variaveis"]
        self.assertIn("BETA_ENTRA_CLIENT_SECRET", v)
        self.assertIn("BETA_CLIENTE_APP_GLPI_SECRET", v)
        self.assertEqual(v, keycloak.variaveis_usadas(self.realm()))
        self.assertTrue(all(x.startswith("BETA_") for x in v))

    def test_nenhum_segredo_em_claro_so_variaveis_de_ambiente(self):
        r = self.realm()
        achados = []

        def andar(o, caminho=""):
            if isinstance(o, dict):
                for k, v in o.items():
                    andar(v, f"{caminho}.{k}")
                    if k.lower() in ("secret", "clientsecret", "bindcredential", "binddn") and not (
                            isinstance(v, str) and v.startswith("$(env:") or isinstance(v, list) and v[0].startswith("$(env:")):
                        achados.append(caminho + "." + k)
            elif isinstance(o, list):
                for i in o:
                    andar(i, caminho)
        andar(r)
        self.assertEqual(achados, [])
        self.assertIn("$(env:BETA_ENTRA_CLIENT_SECRET)", json.dumps(r))


class Tfvars(Base):
    ESQUEMA = _util.CONFIG.parent / "alicerce" / "infra" / "tfvars.schema.json"

    def doc(self):
        return self.json("opentofu/tenant.auto.tfvars.json")

    def test_valida_no_esquema_do_infra_e_o_esquema_e_o_dele(self):
        esq = json.loads(self.ESQUEMA.read_text())
        jsonschema.validate(self.doc(), esq, cls=jsonschema.Draft202012Validator)
        self.assertEqual(self.arq["opentofu/tfvars.schema.json"], self.ESQUEMA.read_bytes())

    def test_uma_variavel_so_e_campos_do_contrato(self):
        d = self.doc()
        self.assertEqual(list(d), ["tenant"])
        t = d["tenant"]
        self.assertEqual(t["esquema_tfvars"], "beta.tfvars/v1")
        self.assertEqual(t["identidade"]["realm"], "beta-3106705")
        self.assertEqual(t["apps"], ["glpi", "nextcloud"])
        for fora in ("perfis", "politicas", "navegador", "edicoes", "uem", "agente_pull", "atualizacao", "travas", "git"):
            self.assertNotIn(fora, t)
        self.assertNotIn("sessao", t["identidade"])  # o realm cuida da sessao; o infra nao a lista

    def test_chaves_na_ordem_do_esquema(self):
        self.assertEqual(list(self.doc()["tenant"])[:4], ["esquema_tfvars", "orgao", "ibge", "esfera"])

    def test_dns_derivado_do_navegador(self):
        dns = self.doc()["tenant"]["dns"]
        self.assertEqual(dns["filtro"], "blocky")
        self.assertEqual(dns["dominios_permitidos"], ["www.gov.br"])

    def test_so_referencias_sops_nenhum_segredo(self):
        d = self.doc()["tenant"]
        self.assertEqual(d["backup"]["segredo_ref"], "sops://backup/credencial-s3")
        for p in d["identidade"]["aplicacao"]["provedores"]:
            if "segredo_ref" in p:
                self.assertTrue(p["segredo_ref"].startswith("sops://"))

    def test_o_renderizador_recusa_o_que_o_contrato_do_infra_recusa(self):
        import comum
        comp = _util.compor_exemplo()
        comp.orgao["porte"] = "GG"
        with self.assertRaises(comum.ErroRender):
            tfvars.tfvars(comum.Contexto(comp))

    def test_o_exemplo_do_infra_tem_os_mesmos_campos(self):
        # o tfvars de exemplo do infra e o nosso para o mesmo tenant divergem so em dns (o infra
        # preenche upstream e lista de bloqueio a mao); o resto precisa bater.
        ref = json.loads((_util.CONFIG.parent / "alicerce" / "infra" / "tenants" / "exemplo-betim" / "tenant.auto.tfvars.json").read_text())
        meu = self.doc()
        ref["tenant"].pop("dns")
        meu["tenant"].pop("dns")
        self.assertEqual(meu, ref)


class Perfis(Base):
    def test_lista_de_pacotes_do_perfil(self):
        p = self.json("perfis/saude.json")
        self.assertIn("token-icp", p["modulos"])
        self.assertIn("opensc", p["pacotes"]["debian"])
        self.assertIn("pcsc-lite", p["pacotes"]["fedora"])
        self.assertEqual(p["sem_mapeamento"], {"apps": [], "modulos": []})

    def test_o_que_nao_tem_mapeamento_aparece_em_vez_de_sumir(self):
        p = self.json("perfis/escola.json")
        total = p["sem_mapeamento"]["modulos"] + p["sem_mapeamento"]["apps"]
        self.assertEqual(sorted(set(total)), sorted(total))
        self.assertEqual(self.json("perfis/indice.json")["secretarias"]["educacao"]["edicao"], "escolar")


class Cli(unittest.TestCase):
    def rodar(self, *args):
        return subprocess.run([PY, str(RENDER), *args], capture_output=True, text=True)

    def test_cli_grava_e_e_reprodutivel(self):
        with tempfile.TemporaryDirectory() as t:
            a, b = Path(t) / "a", Path(t) / "b"
            for d in (a, b):
                r = self.rodar("--tenant", str(_util.EXEMPLO), "--saida", str(d), "--tema-id", "c" * 32)
                self.assertEqual(r.returncode, 0, r.stderr)
            fa = {p.relative_to(a): p.read_bytes() for p in a.rglob("*") if p.is_file()}
            fb = {p.relative_to(b): p.read_bytes() for p in b.rglob("*") if p.is_file()}
            self.assertEqual(fa, fb)
            self.assertIn(Path("keycloak/realm-beta-3106705.json"), fa)

    def test_so_e_renderizador_desconhecido(self):
        with tempfile.TemporaryDirectory() as t:
            r = self.rodar("--tenant", str(_util.EXEMPLO), "--saida", t, "--so", "keycloak,perfis")
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertFalse((Path(t) / "chromium").exists())
            r = self.rodar("--tenant", str(_util.EXEMPLO), "--saida", t, "--so", "nada")
            self.assertEqual(r.returncode, 1)
            self.assertIn("desconhecido", r.stderr)

    def test_tenant_invalido_nao_grava_nada(self):
        t = _util.TenantTemporario()
        self.addCleanup(t.limpar)
        t.editar("tenant.yaml", lambda d: d.update(travas={"usb": "liberar"}))
        saida = t.raiz.parent / "saida"
        r = self.rodar("--tenant", str(t.raiz), "--saida", str(saida))
        self.assertEqual(r.returncode, 1)
        self.assertFalse(saida.exists())

    def test_segredo_na_saida_bloqueia(self):
        t = _util.TenantTemporario()
        self.addCleanup(t.limpar)
        # a validacao ja recusa; confirma que o renderizador tambem barra se algo vazar
        comp = _util.compor_exemplo()
        comp.orgao["navegador"]["pagina_inicial"] = "https://x.example/?token=AKIAIOSFODNN7EXAMPLE"
        for s in comp.secretarias.values():
            s["navegador"]["pagina_inicial"] = comp.orgao["navegador"]["pagina_inicial"]
        with self.assertRaises(renderizar.ErroRender):
            renderizar.renderizar_tudo(comp, tema_id="d" * 32)


if __name__ == "__main__":
    unittest.main()
