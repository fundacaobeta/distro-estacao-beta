import json
import os
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

import _util
from _util import ASSINATURA, Mundo, agora, iso, precisa_minisign, sh

import minisign_py as ms
import verificar as vf

# --- vetor de teste do RFC 8032, secao 7.1 (TEST 1, mensagem vazia): dado publico do padrao
RFC_PK = bytes.fromhex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a")
RFC_SIG = bytes.fromhex("e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b")


class Ed25519(unittest.TestCase):
    def test_vetor_rfc8032(self):
        self.assertTrue(ms.ed25519_verificar(RFC_PK, b"", RFC_SIG))

    def test_rejeita_mensagem_ou_assinatura_alterada(self):
        self.assertFalse(ms.ed25519_verificar(RFC_PK, b"x", RFC_SIG))
        ruim = bytearray(RFC_SIG)
        ruim[40] ^= 1
        self.assertFalse(ms.ed25519_verificar(RFC_PK, b"", bytes(ruim)))

    def test_rejeita_s_maior_que_L(self):  # maleabilidade
        s = int.from_bytes(RFC_SIG[32:], "little") + ms._L
        if s < 2**256:
            self.assertFalse(ms.ed25519_verificar(RFC_PK, b"", RFC_SIG[:32] + s.to_bytes(32, "little")))

    def test_extrair_recusa_caminho_perigoso(self):
        with tempfile.TemporaryDirectory() as t:
            for ruim in ("../fora", "/etc/passwd", "a/../../fora"):
                with self.assertRaises(vf.Recusado):
                    vf.extrair({ruim: b"x"}, Path(t) / "d")

    def test_troca_atomica_de_link(self):
        with tempfile.TemporaryDirectory() as t:
            t = Path(t)
            (t / "a").mkdir()
            (t / "b").mkdir()
            vf.trocar_link(t / "atual", "a")
            vf.trocar_link(t / "atual", "b")
            self.assertEqual(os.readlink(t / "atual"), "b")
            self.assertEqual([p.name for p in t.iterdir() if p.name.startswith(".")], [])


@precisa_minisign
class MinisignReal(unittest.TestCase):
    """Interoperabilidade: o minisign assina, o verificador Python confere."""

    @classmethod
    def setUpClass(cls):
        cls.m = Mundo()

    @classmethod
    def tearDownClass(cls):
        cls.m.limpar()

    def test_assinatura_real_confere_e_adulteracao_nao(self):
        arq = self.m.raiz / "dado.txt"
        arq.write_bytes(b"conteudo assinado")
        r = sh("minisign", "-S", "-s", self.m.k("tenant"), "-m", arq, "-t", "beta.teste tenant=x")
        self.assertEqual(r.returncode, 0, r.stderr)
        chave = ms.ler_chave_publica(self.m.pub("tenant").read_text())
        sig = Path(str(arq) + ".minisig").read_text()
        self.assertEqual(ms.verificar(b"conteudo assinado", sig, chave), "beta.teste tenant=x")
        with self.assertRaises(ms.ErroAssinatura):
            ms.verificar(b"conteudo adulterado", sig, chave)
        outra = ms.ler_chave_publica(self.m.pub("outro").read_text())
        with self.assertRaises(ms.ErroAssinatura):
            ms.verificar(b"conteudo assinado", sig, outra)
        # comentario confiavel trocado a mao invalida a assinatura global
        troc = sig.replace("tenant=x", "tenant=y")
        with self.assertRaises(ms.ErroAssinatura):
            ms.verificar(b"conteudo assinado", troc, chave)

    def test_formato_legado_so_com_permissao_explicita(self):
        arq = self.m.raiz / "legado.txt"
        arq.write_bytes(b"legado")
        sh("minisign", "-S", "-l", "-s", self.m.k("tenant"), "-m", arq)
        chave = ms.ler_chave_publica(self.m.pub("tenant").read_text())
        sig = Path(str(arq) + ".minisig").read_text()
        with self.assertRaises(ms.ErroAssinatura):
            ms.verificar(b"legado", sig, chave)
        ms.verificar(b"legado", sig, chave, aceitar_legado=True)

    def test_id_da_chave_igual_ao_do_minisign(self):
        chave = ms.ler_chave_publica(self.m.pub("tenant").read_text())
        self.assertIn(chave.id_hex, self.m.pub("tenant").read_text())

    def test_assinar_sh_recusa_sem_minisign(self):
        r = sh(ASSINATURA / "assinar.sh", "gerar-chave", "x", self.m.raiz / "k", env={"BETA_MINISIGN": "nao-existe-minisign"})
        self.assertEqual(r.returncode, 1)
        self.assertIn("minisign nao encontrado", r.stderr)


@precisa_minisign
class FluxoDePull(unittest.TestCase):
    """Cadeia Fundacao -> tenant -> pacote, ponta a ponta com puxar.sh."""

    def setUp(self):
        import gerar_pacote as gp
        import _util as u  # noqa: F401
        self.gp = gp
        self.m = Mundo()
        self.addCleanup(self.m.limpar)
        self.nucleo = _util.CONFIG / "nucleo"
        self.exemplo = _util.CONFIG / "tenants" / "exemplo-betim"
        self.tenant_dir = self.m.raiz / "repo-tenant"
        shutil.copytree(self.exemplo, self.tenant_dir)
        self.m.autorizar()
        self.m.revogar()

    def pacote(self, nome, horas_atras, editar=None):
        if editar:
            import yaml
            f = self.tenant_dir / "tenant.yaml"
            d = yaml.safe_load(f.read_text())
            editar(d)
            f.write_text(yaml.safe_dump(d, allow_unicode=True, sort_keys=False))
        saida = self.m.raiz / "saida" / nome
        r = self.gp.gerar(self.tenant_dir, self.nucleo, saida, canal="piloto",
                          data_emissao=iso(agora() - __import__("datetime").timedelta(hours=horas_atras)))
        return saida, r["hash"]

    def publicar(self, nome, horas_atras, editar=None, chave="tenant"):
        saida, h = self.pacote(nome, horas_atras, editar)
        self.m.publicar(saida, chave=chave)
        return h

    # ------------------------------------------------------------ caminho feliz
    # CA5 gestao/configuracao-como-codigo (aceita o pacote do proprio tenant)
    def test_primeira_aplicacao_e_depois_sem_novidade(self):
        h = self.publicar("a", 2)
        r = self.m.puxar()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.m.atual(), f"versoes/{h}")
        self.assertTrue((self.m.estado / "versoes" / h / "orgao.json").is_file())
        r2 = self.m.puxar()
        self.assertEqual(r2.returncode, 0)
        self.assertIn("sem-novidade", r2.stdout)
        relato = json.loads((self.m.estado / "relato.json").read_text())
        self.assertEqual(set(relato), {"hash", "hora", "resultado", "tenant"})  # sem nome de usuario

    def test_atualizacao_guarda_o_anterior(self):
        h1 = self.publicar("a", 3)
        self.assertEqual(self.m.puxar().returncode, 0)
        h2 = self.publicar("b", 1, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        self.assertNotEqual(h1, h2)
        self.assertEqual(self.m.puxar().returncode, 0)
        self.assertEqual(self.m.atual(), f"versoes/{h2}")
        self.assertEqual(os.readlink(self.m.estado / "anterior"), f"versoes/{h1}")

    # ------------------------------------------------------------ recusas (nada muda)
    def recusado(self, r, trecho):
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.assertIn(trecho, r.stderr)
        self.assertIsNone(self.m.atual())

    # CA5 gestao/configuracao-como-codigo
    def test_pacote_adulterado(self):
        h = self.publicar("a", 2)
        arq = [p for p in self.m.esp_t.glob("pacote-*") if not p.name.endswith((".minisig", ".json"))][0]
        dados = bytearray(arq.read_bytes())
        dados[len(dados) // 2] ^= 0xFF
        arq.write_bytes(bytes(dados))
        self.recusado(self.m.puxar(), "assinatura invalida")

    def test_sem_assinatura_do_pacote(self):
        self.publicar("a", 2)
        for p in self.m.esp_t.glob("pacote-*.minisig"):
            p.unlink()
        r = self.m.puxar()
        self.assertEqual(r.returncode, 4)  # sem o .minisig o agente trata como pacote inacessivel
        self.assertIsNone(self.m.atual())

    # CA5 gestao/configuracao-como-codigo
    def test_pacote_assinado_pela_chave_de_outro_tenant(self):
        self.m.autorizar(tenant="outra-prefeitura", chave="outro")
        self.publicar("a", 2, chave="outro")
        self.recusado(self.m.puxar(), "outra chave")  # o ponteiro foi assinado por chave nao autorizada

    def test_chave_sem_autorizacao_da_fundacao(self):
        self.publicar("a", 2, chave="intruso")  # a autorizacao publicada e a da chave "tenant"
        self.recusado(self.m.puxar(), "outra chave")

    def test_autorizacao_de_outro_tenant_copiada_com_o_nome_do_nosso(self):
        self.m.autorizar(tenant="outra-prefeitura", chave="tenant", destino_nome=self.m.tenant)
        self.publicar("a", 2)
        self.recusado(self.m.puxar(), "autorizacao")

    def test_autorizacao_assinada_por_quem_nao_e_a_fundacao(self):
        self.m.autorizar(assinar_com="intruso")
        self.publicar("a", 2)
        self.recusado(self.m.puxar(), "outra chave")

    def test_autorizacao_expirada(self):
        self.m.autorizar(dias=1)
        self.publicar("a", 2)
        r = self.m.puxar(agora=iso(agora() + __import__("datetime").timedelta(days=3)))
        self.assertEqual(r.returncode, 2)

    # CA5 gestao/configuracao-como-codigo
    def test_pacote_expirado(self):
        self.m.autorizar(dias=400)
        self.m.revogar(dias=400)
        self.publicar("a", 2)
        r = self.m.puxar(agora=iso(agora() + __import__("datetime").timedelta(days=60)))
        self.assertEqual(r.returncode, 2)
        self.assertIn("expirado", r.stderr)

    def test_lista_de_revogacao_expirada(self):
        self.publicar("a", 2)
        r = self.m.puxar(agora=iso(agora() + __import__("datetime").timedelta(days=10)))
        self.assertEqual(r.returncode, 2)
        self.assertIn("expirou", r.stderr)

    def test_chave_do_tenant_revogada(self):
        chave = ms.ler_chave_publica(self.m.pub("tenant").read_text())
        self.m.revogar(serial=2, chaves=[chave.id_hex])
        self.publicar("a", 2)
        self.recusado(self.m.puxar(), "revogada")

    def test_pacote_proibido_pela_revogacao(self):
        saida, h = self.pacote("a", 2)
        self.m.publicar(saida)
        self.m.revogar(serial=2, pacotes=[h])
        self.recusado(self.m.puxar(), "proibido")

    def test_serial_de_revogacao_nao_volta(self):
        self.m.revogar(serial=5)
        self.publicar("a", 2)
        self.assertEqual(self.m.puxar().returncode, 0)
        self.m.revogar(serial=4)  # atacante serve lista antiga (ainda valida e assinada)
        self.publicar("b", 1, editar=lambda d: d["agente_pull"].update(intervalo_horas=4))
        r = self.m.puxar()
        self.assertEqual(r.returncode, 2)
        self.assertIn("serial", r.stderr)

    def test_ponteiro_mais_antigo_e_recusado(self):
        self.publicar("a", 3)
        velho = {p.name: p.read_bytes() for p in (self.m.esp_t / "canais").iterdir()}  # ponteiro legitimo, hoje antigo
        self.assertEqual(self.m.puxar().returncode, 0)
        h_novo = self.publicar("b", 2, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        self.assertEqual(self.m.puxar().returncode, 0)
        for nome, dados in velho.items():  # replay do ponteiro antigo (assinado) no espelho
            (self.m.esp_t / "canais" / nome).write_bytes(dados)
        r = self.m.puxar()
        self.assertEqual(r.returncode, 2)
        self.assertIn("mais antigo", r.stderr)
        self.assertEqual(self.m.atual(), f"versoes/{h_novo}")

    def test_rollback_legitimo_e_um_ponteiro_novo_para_o_hash_antigo(self):
        h_velho = self.publicar("a", 3)
        self.assertEqual(self.m.puxar().returncode, 0)
        self.publicar("b", 2, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        self.assertEqual(self.m.puxar().returncode, 0)
        ponteiro = self.m.esp_t / "canais" / "piloto.json"
        d = json.loads(ponteiro.read_text())
        d.update(pacote=h_velho, emitido_em=iso(agora()))  # mover o ponteiro de volta, com data nova
        saida = self.m.raiz / "saida" / "rb"
        (saida / "canais").mkdir(parents=True)
        (saida / "canais" / "piloto.json").write_text(json.dumps(d))
        self.assertEqual(sh(ASSINATURA / "assinar.sh", "pacote", "--chave", self.m.k("tenant"), "--tenant", self.m.tenant,
                            "--saida", saida).returncode, 0)
        for f in (saida / "canais").iterdir():
            shutil.copy(f, ponteiro.parent / f.name)
        r = self.m.puxar()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.m.atual(), f"versoes/{h_velho}")

    # ------------------------------------------------------------ aplicacao e rollback
    def test_falha_na_aplicacao_volta_ao_anterior(self):
        h1 = self.publicar("a", 3)
        self.assertEqual(self.m.puxar().returncode, 0)
        self.publicar("b", 1, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        r = self.m.puxar(aplicar="false")
        self.assertEqual(r.returncode, 3)
        self.assertEqual(self.m.atual(), f"versoes/{h1}")
        self.assertEqual(json.loads((self.m.estado / "relato.json").read_text())["resultado"], "aplicacao-falhou-voltou")
        # a marca d'agua nao avancou: tentar de novo com aplicacao boa funciona
        r = self.m.puxar(aplicar="true")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)

    def test_falha_de_saude_volta_e_reaplica_o_anterior(self):
        h1 = self.publicar("a", 3)
        self.assertEqual(self.m.puxar().returncode, 0)
        self.publicar("b", 1, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        log = self.m.raiz / "aplicados.log"
        aplicar = f'sh -c \'echo "$(basename $1)" >> {log}\' _'
        r = self.m.puxar(aplicar=aplicar, saude="false")
        self.assertEqual(r.returncode, 3, r.stdout + r.stderr)
        self.assertEqual(self.m.atual(), f"versoes/{h1}")
        self.assertEqual(log.read_text().split()[-1], h1)  # o ultimo a ser aplicado foi o anterior

    def test_simulacao_que_falha_nao_aplica(self):
        self.publicar("a", 2)
        r = self.m.puxar(simular="false")
        self.assertEqual(r.returncode, 3)
        self.assertIsNone(self.m.atual())

    def test_sem_rede_usa_metadados_em_cache_e_sem_cache_para(self):
        self.publicar("a", 3)
        self.assertEqual(self.m.puxar().returncode, 0)
        h2 = self.publicar("b", 1, editar=lambda d: d["agente_pull"].update(intervalo_horas=3))
        for f in list(self.m.esp_f.iterdir()):
            f.unlink()
        r = self.m.puxar()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual(self.m.atual(), f"versoes/{h2}")
        shutil.rmtree(self.m.estado / "meta")
        r = self.m.puxar()
        self.assertEqual(r.returncode, 4)

    def test_http_sem_tls_e_recusado(self):
        r = sh(ASSINATURA / "puxar.sh", "--tenant", "x", "--canal", "piloto", "--fundacao-pub", self.m.fundacao_pub,
               "--estado", self.m.estado, "--espelho-tenant", "http://exemplo.invalid", "--espelho-fundacao", "http://exemplo.invalid")
        self.assertEqual(r.returncode, 4)

    def test_so_guarda_n_versoes(self):
        for i in range(4):
            self.publicar(f"p{i}", 4 - i, editar=lambda d, i=i: d["agente_pull"].update(intervalo_horas=2 + i))
            self.assertEqual(self.m.puxar(guardar=2).returncode, 0)
        self.assertLessEqual(len(list((self.m.estado / "versoes").iterdir())), 3)  # 2 recentes + garantidos


@unittest.skipUnless(_util.TEM_SSH_GIT, "git e ssh-keygen sao necessarios")
class TagDoNucleo(unittest.TestCase):
    """git tag -v com chave SSH (gpg.format=ssh). Repositorio e chaves descartaveis em /tmp."""

    @classmethod
    def setUpClass(cls):
        cls._tmp = tempfile.TemporaryDirectory(prefix="beta-tag-")
        t = Path(cls._tmp.name)
        cls.repo = t / "nucleo-repo"
        (cls.repo / "config").mkdir(parents=True)
        shutil.copytree(_util.CONFIG / "nucleo", cls.repo / "config" / "nucleo")
        for nome in ("fundacao", "intruso"):
            assert sh("ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", nome, "-f", t / nome).returncode == 0
        cls.chave = t / "fundacao"
        cls.allowed = t / "allowed_signers"
        cls.allowed.write_text(f"fundacao@beta.exemplo namespaces=\"git\" {(t / 'fundacao.pub').read_text()}")
        cls.git(["init", "-q", "-b", "main"])
        for k, v in (("user.name", "Teste"), ("user.email", "teste@beta.exemplo"), ("commit.gpgsign", "false"),
                     ("gpg.format", "ssh"), ("gpg.ssh.allowedSignersFile", str(cls.allowed))):
            cls.git(["config", k, v])
        cls.git(["add", "-A"])
        cls.git(["commit", "-q", "-m", "nucleo de teste"])
        versao = (_util.CONFIG / "nucleo" / "VERSAO").read_text().strip()
        cls.versao = versao
        cls.lock = t / "nucleo.lock"
        cls.lock.write_text(f'versao: "{versao}"\nsha256: "{vf.hash_nucleo(cls.repo / "config" / "nucleo")}"\n')

    @classmethod
    def tearDownClass(cls):
        cls._tmp.cleanup()

    @classmethod
    def git(cls, args):
        r = sh("git", "-C", cls.repo, *args)
        assert r.returncode == 0, r.stderr
        return r

    def marcar(self, assinada, chave=None):
        tag = f"v{self.versao}"
        sh("git", "-C", self.repo, "tag", "-d", tag)
        if assinada:
            self.git(["-c", f"user.signingkey={chave or self.chave}", "tag", "-s", "-m", "nucleo", tag])
        else:
            self.git(["tag", "-a", "-m", "sem assinatura", tag])

    def verificar(self, lock=None):
        return vf.verificar_tag_nucleo(lock or self.lock, self.repo, self.allowed)

    def test_hash_do_nucleo_igual_ao_do_compor(self):
        import compor
        self.assertEqual(vf.hash_nucleo(_util.CONFIG / "nucleo"), compor.hash_nucleo(_util.CONFIG / "nucleo"))

    def test_tag_assinada_com_hash_certo(self):
        self.marcar(True)
        self.assertEqual(self.verificar(), self.versao)

    def test_tag_sem_assinatura_e_recusada(self):
        self.marcar(False)
        with self.assertRaises(vf.Recusado):
            self.verificar()

    def test_tag_assinada_por_chave_fora_da_lista(self):
        self.marcar(True, chave=self.chave.parent / "intruso")
        with self.assertRaises(vf.Recusado):
            self.verificar()

    def test_hash_diferente_do_lock(self):
        self.marcar(True)
        ruim = self.lock.parent / "ruim.lock"
        ruim.write_text(f'versao: "{self.versao}"\nsha256: "{"0" * 64}"\n')
        with self.assertRaises(vf.Recusado):
            self.verificar(ruim)

    def test_tag_inexistente(self):
        sh("git", "-C", self.repo, "tag", "-d", f"v{self.versao}")
        with self.assertRaises(vf.Recusado):
            self.verificar()

    def test_le_o_lock_do_tenant_de_exemplo(self):
        v, h = vf.ler_lock(_util.CONFIG / "tenants" / "exemplo-betim" / "nucleo.lock")
        self.assertEqual(v, "1.0.0")
        self.assertEqual(len(h), 64)


if __name__ == "__main__":
    unittest.main()
