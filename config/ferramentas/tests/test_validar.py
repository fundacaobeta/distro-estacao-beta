import copy
import datetime as dt
import unittest

import _util  # noqa: F401
import compor
import validar

HOJE = dt.date(2026, 1, 15)


def validar_tenant(t, **kw):
    kw.setdefault("hoje", HOJE)
    rel, _ = validar.validar_tenant(t.raiz, _util.NUCLEO, **kw)
    return rel


class Base(unittest.TestCase):
    def setUp(self):
        self.t = _util.TenantTemporario()
        self.addCleanup(self.t.limpar)

    def edita(self, f):
        self.t.editar("tenant.yaml", f)
        return validar_tenant(self.t)

    def assertErro(self, rel, *trechos):
        texto = "\n".join(rel.erros)
        self.assertFalse(rel.ok, "esperava erro, mas passou")
        for trecho in trechos:
            self.assertIn(trecho, texto)


class EsquemaPublicado(unittest.TestCase):
    def test_esquema_e_json_schema_2020_12_valido(self):
        from jsonschema import Draft202012Validator
        Draft202012Validator.check_schema(validar.carregar_esquema())

    def test_toda_propriedade_tem_descricao_impacto_e_risco(self):
        faltando = []

        def andar(no, caminho):
            if isinstance(no, dict):
                props = no.get("properties")
                if isinstance(props, dict):
                    for nome, sub in props.items():
                        for chave in ("x-descricao", "x-impacto", "x-risco"):
                            if chave not in sub:
                                faltando.append(f"{caminho}.{nome}:{chave}")
                        if "x-risco" in sub and sub["x-risco"] not in ("baixo", "alto"):
                            faltando.append(f"{caminho}.{nome}:x-risco invalido")
                for k, v in no.items():
                    if k != "properties":
                        andar(v, f"{caminho}.{k}")
                    else:
                        for nome, sub in v.items():
                            andar(sub, f"{caminho}.{nome}")
            elif isinstance(no, list):
                for i, v in enumerate(no):
                    andar(v, f"{caminho}[{i}]")

        andar(validar.carregar_esquema(), "")
        self.assertEqual(faltando, [])

    def test_blocos_exigidos_pela_spec_existem(self):
        props = validar.carregar_esquema()["properties"]
        for bloco in ("identidade", "edicoes", "perfis", "politicas", "navegador", "servicos_base", "uem", "atualizacao", "travas"):
            self.assertIn(bloco, props)


class TenantsValidos(Base):
    def test_exemplo_betim_passa(self):
        rel = validar_tenant(self.t)
        self.assertEqual(rel.erros, [])

    def _porte(self, porte, replicas, **extra):
        def f(d):
            d["porte"] = porte
            d["identidade"]["maquina"]["replicas"] = replicas
            d.update(extra)
        return self.edita(f)

    def test_portes_p_m_g_validos(self):
        self.assertEqual(self._porte("P", 1).erros, [])
        self.assertEqual(self._porte("M", 2).erros, [])
        self.assertEqual(self._porte("G", 3).erros, [])


class TenantsInvalidos(Base):
    def test_porte_p_nao_desliga_backup(self):
        def f(d):
            d["porte"] = "P"
            d["identidade"]["maquina"]["replicas"] = 1
            d["backup"]["habilitado"] = False
        self.assertErro(self.edita(f), "porte P nao pode desligar o backup")

    def test_campo_desconhecido_e_enum_invalido(self):
        def f(d):
            d["inventado"] = 1
            d["uem"]["painel"] = "jumpcloud"
        rel = self.edita(f)
        self.assertErro(rel, "nao previsto(s) no esquema: inventado", "uem.painel: valor 'jumpcloud' invalido; aceitos: fleet-free, openuem")

    def test_campo_obrigatorio_ausente(self):
        self.assertErro(self.edita(lambda d: d.pop("dominio")), "obrigatorio(s) ausente(s): dominio")

    def test_cloudflare_so_workers_e_access(self):
        self.assertErro(self.edita(lambda d: d["cloudflare"].update({"r2": True})), "cloudflare", "nao previsto(s)")

    def test_segredo_em_texto_claro_e_barrado(self):
        def f(d):
            d["identidade"]["aplicacao"]["provedores"][1]["segredo_ref"] = "valor-em-claro"
            d["backup"]["senha"] = "hunter2hunter2"
        rel = self.edita(f)
        self.assertErro(rel, "segredo_ref", "campo sensivel com valor em texto claro")

    def test_chave_privada_e_credencial_em_url(self):
        def f(d):
            d["navegador"]["pagina_inicial"] = "https://usuario:senha@intranet.exemplo.gov.br/"
        self.assertErro(self.edita(f), "credencial dentro de URL")

    def test_cpf_e_barrado(self):
        self.assertErro(self.edita(lambda d: d["perfis"]["atendimento-cidadao"].update({"descricao": "Balcao de 123.456.789-09"})), "CPF")

    def test_realm_diferente_de_beta_ibge(self):
        self.assertErro(self.edita(lambda d: d["identidade"].update({"realm": "beta-outro"})), "deveria ser 'beta-3106705'")

    def test_login_nuvem_sem_provedor(self):
        self.assertErro(self.edita(lambda d: d["identidade"]["maquina"].update({"login_nuvem": "google"})), "nao tem o provedor google")

    def test_perfil_inexistente(self):
        self.assertErro(self.edita(lambda d: d["secretarias"]["saude"].update({"perfil": "fantasma"})), "perfil 'fantasma' nao existe")

    def test_replicas_do_porte_g(self):
        self.assertErro(self.edita(lambda d: d["identidade"]["maquina"].update({"replicas": 1})), "exige 2 ou mais replicas")

    def test_nivel_suporte_nao_e_editavel(self):
        self.assertErro(self.edita(lambda d: d["identidade"]["maquina"].update({"nivel_suporte": "suportado-com-ressalva"})), "derivado do provedor")

    def test_caminho_de_politica_fora_de_estacao_politicas(self):
        self.assertErro(self.edita(lambda d: d["politicas"]["arquivos"].append("../segredo.yaml")), "politicas.arquivos")

    def test_trava_afrouxada_no_tenant_e_mensagem_em_portugues(self):
        rel = self.edita(lambda d: d["travas"].update({"usb": "liberar"}))
        self.assertErro(rel, "tentou afrouxar a trava", "Uma trava so pode ser reforcada")

    def test_flatpak_de_usuario_na_secretaria(self):
        self.t.escrever("secretarias/saude.yaml", {"travas": {"flatpak_usuario": "permitir"}})
        self.assertErro(validar_tenant(self.t), "flatpak_usuario", "afrouxar")

    def test_lock_desatualizado(self):
        (self.t.raiz / "nucleo.lock").write_text('versao: "1.0.0"\nsha256: "0000"\n')
        self.assertErro(validar_tenant(self.t), "nucleo.lock: sha256 nao confere")

    def test_lock_ausente(self):
        (self.t.raiz / "nucleo.lock").unlink()
        self.assertErro(validar_tenant(self.t), "nucleo.lock: arquivo ausente")

    def test_versao_do_nucleo_inexistente(self):
        self.assertErro(self.edita(lambda d: d["nucleo"].update({"versao": "9.9.9"})), "nucleo.versao")


class Excecoes(Base):
    def _excecao(self, vencimento):
        self.t.escrever("excecoes/usb-mesa-digitalizadora-educacao.yaml", {
            "alvo": "travas.usb", "escopo": {"secretaria": "educacao"},
            "justificativa": "Mesa digitalizadora do laboratorio de arte.",
            "dono": "beta-ti", "vencimento": vencimento,
        })

    # CA3 gestao/configuracao-como-codigo
    def test_excecao_vencida_reprova(self):
        self._excecao(dt.date(2026, 1, 14))
        self.assertErro(validar_tenant(self.t), "excecao vencida em 2026-01-14")

    # CA3 gestao/configuracao-como-codigo
    def test_excecao_a_15_dias_avisa(self):
        self._excecao(dt.date(2026, 1, 30))
        rel = validar_tenant(self.t)
        self.assertTrue(rel.ok, rel.erros)
        self.assertTrue(any("vence em 15 dia(s)" in a for a in rel.avisos), rel.avisos)

    def test_excecao_longe_nao_avisa(self):
        self._excecao(dt.date(2026, 2, 1))
        rel = validar_tenant(self.t)
        self.assertTrue(rel.ok)
        self.assertEqual([a for a in rel.avisos if "excecoes/" in a], [])

    def test_excecao_sem_dono_e_sem_vencimento(self):
        self.t.escrever("excecoes/x.yaml", {"alvo": "travas.usb", "justificativa": "Motivo longo o bastante aqui."})
        self.assertErro(validar_tenant(self.t), "ausente: dono", "ausente: vencimento")

    def test_vencimento_texto_invalido(self):
        self._excecao("amanha")
        self.assertErro(validar_tenant(self.t), "vencimento invalido")


class Politicas(Base):
    def test_arquivos_citados_precisam_existir_quando_se_pede(self):
        rel = validar_tenant(self.t, raiz_politicas=self.t.raiz)
        self.assertErro(rel, "arquivo citado nao existe", "estacao/politicas/navegador/base.yaml")

    def test_arquivos_existentes_passam(self):
        for ref in ("navegador/base.yaml", "travas/base.yaml", "perfis/atendimento-cidadao.yaml"):
            arq = self.t.raiz / "estacao" / "politicas" / ref
            arq.parent.mkdir(parents=True, exist_ok=True)
            arq.write_text("x: 1\n")
        self.assertTrue(validar_tenant(self.t, raiz_politicas=self.t.raiz).ok)


class Cli(Base):
    def test_codigo_de_saida(self):
        self.assertEqual(validar.main(["--tenant", str(self.t.raiz), "--nucleo", str(_util.NUCLEO), "--hoje", "2026-01-15"]), 0)
        self.t.editar("tenant.yaml", lambda d: d.pop("dominio"))
        self.assertEqual(validar.main(["--tenant", str(self.t.raiz), "--nucleo", str(_util.NUCLEO), "--hoje", "2026-01-15"]), 1)


if __name__ == "__main__":
    unittest.main()
