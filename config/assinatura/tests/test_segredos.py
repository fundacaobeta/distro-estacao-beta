import json
import os
import sys
import shutil
import stat
import tempfile
import unittest
from pathlib import Path

import yaml

import _util
from _util import ASSINATURA, sh

SEGREDOS = ASSINATURA / "segredos" / "segredos.sh"
REFS = ASSINATURA / "segredos" / "refs.py"
TEM = shutil.which("age-keygen") is not None and shutil.which("sops") is not None
precisa = unittest.skipUnless(TEM, "age e sops nao encontrados (veja README: BETA_BIN ou instale)")
VALOR = "valor-secreto-de-teste-9f3a"


class Refs(unittest.TestCase):
    def test_traducao(self):
        r = sh(sys.executable, REFS, "caminho", "sops://backup/credencial-s3")
        self.assertEqual(r.stdout.split(), ["backup.sops.yaml", '["credencial-s3"]'])

    def test_recusa_referencia_perigosa(self):
        for ruim in ("sops://../etc/passwd", "sops://a", "sops://a/b c", "http://x/y", "sops://a//b"):
            self.assertNotEqual(sh(sys.executable, REFS, "caminho", ruim).returncode, 0, ruim)

    def test_exemplo_do_repositorio_aponta_para_arquivos_que_nao_existem_no_exemplo(self):
        r = sh(sys.executable, REFS, "checar", _util.CONFIG / "tenants" / "exemplo-betim")
        self.assertEqual(r.returncode, 1)  # o exemplo nao traz segredos (e nao deve trazer)
        self.assertIn("credencial-s3", r.stderr)


class ValidadorRecusaClaro(unittest.TestCase):
    def test_validador_recusa_segredo_em_claro_e_aceita_referencia(self):
        import validar
        t = _util.__dict__.get("T")  # noqa
        spec_util = __import__("importlib").util
        sp = spec_util.spec_from_file_location("uf", _util.FERRAMENTAS / "tests" / "_util.py")
        m = spec_util.module_from_spec(sp)
        sp.loader.exec_module(m)
        t = m.TenantTemporario()
        self.addCleanup(t.limpar)
        t.editar("tenant.yaml", lambda d: d["backup"].update(senha_s3="hunter2-em-claro"))
        rel, _ = validar.validar_tenant(t.raiz, _util.CONFIG / "nucleo")
        self.assertFalse(rel.ok)
        self.assertTrue(any("sops://" in e for e in rel.erros), rel.erros)


@precisa
class FluxoSops(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="beta-sops-")
        self.addCleanup(self._tmp.cleanup)
        t = Path(self._tmp.name)
        self.tenant = t / "tenant"
        shutil.copytree(_util.CONFIG / "tenants" / "exemplo-betim", self.tenant)
        self.chave = t / "ci.agekey"
        r = sh(SEGREDOS, "gerar-chave", self.chave)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.pub = r.stdout.strip()
        self.assertTrue(self.pub.startswith("age1"))
        self.env = {"SOPS_AGE_KEY_FILE": str(self.chave)}
        self.assertEqual(sh(SEGREDOS, "iniciar", self.tenant, self.pub).returncode, 0)

    def definir(self, ref, valor=VALOR):
        return sh(SEGREDOS, "definir", self.tenant, ref, entrada=valor + "\n", env=self.env)

    def ler(self, ref, env=None):
        return sh(SEGREDOS, "ler", self.tenant, ref, env=env or self.env)

    def test_chave_privada_so_o_dono_le(self):
        self.assertEqual(stat.S_IMODE(self.chave.stat().st_mode), 0o600)
        self.assertNotIn(self.chave.read_text().splitlines()[-1], (self.tenant / ".sops.yaml").read_text())  # so a publica vai ao repo

    def test_criar_ler_atualizar(self):
        r = self.definir("sops://backup/credencial-s3")
        self.assertEqual(r.returncode, 0, r.stderr)
        arq = self.tenant / "segredos" / "backup.sops.yaml"
        self.assertNotIn(VALOR, arq.read_text())
        self.assertIn("ENC[AES256_GCM", arq.read_text())
        self.assertEqual(self.ler("sops://backup/credencial-s3").stdout, VALOR)
        self.assertEqual(self.definir("sops://backup/credencial-s3", "novo-valor").returncode, 0)
        self.assertEqual(self.ler("sops://backup/credencial-s3").stdout, "novo-valor")
        self.assertEqual(self.definir("sops://backup/outra").returncode, 0)  # segunda chave no mesmo arquivo
        self.assertEqual(self.ler("sops://backup/outra").stdout, VALOR)

    def test_sem_a_chave_privada_nao_decifra(self):
        self.definir("sops://backup/credencial-s3")
        outra = Path(self._tmp.name) / "outra.agekey"
        sh(SEGREDOS, "gerar-chave", outra)
        r = self.ler("sops://backup/credencial-s3", env={"SOPS_AGE_KEY_FILE": str(outra)})
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn(VALOR, r.stdout + r.stderr)

    def test_tenant_de_exemplo_com_os_dois_segredos_passa_no_checar(self):
        self.assertEqual(sh(SEGREDOS, "checar", self.tenant).returncode, 1)  # ainda nao existem
        self.assertEqual(self.definir("sops://backup/credencial-s3").returncode, 0)
        self.assertEqual(self.definir("sops://identidade/entra-cliente").returncode, 0)
        r = sh(SEGREDOS, "checar", self.tenant)
        self.assertEqual(r.returncode, 0, r.stderr)
        # e o validador do contrato continua aceitando o tenant com as referencias
        import validar
        rel, _ = validar.validar_tenant(self.tenant, _util.CONFIG / "nucleo")
        self.assertTrue(rel.ok, rel.erros)

    def test_checar_pega_arquivo_em_claro_chave_ausente_e_valor_misturado(self):
        self.definir("sops://backup/credencial-s3")
        self.definir("sops://identidade/entra-cliente")
        seg = self.tenant / "segredos"
        # 1. chave ausente
        t = yaml.safe_load((self.tenant / "tenant.yaml").read_text())
        t["backup"]["segredo_ref"] = "sops://backup/nao-existe"
        (self.tenant / "tenant.yaml").write_text(yaml.safe_dump(t, allow_unicode=True, sort_keys=False))
        r = sh(SEGREDOS, "checar", self.tenant)
        self.assertEqual(r.returncode, 1)
        self.assertIn("nao existe", r.stderr)
        t["backup"]["segredo_ref"] = "sops://backup/credencial-s3"
        (self.tenant / "tenant.yaml").write_text(yaml.safe_dump(t, allow_unicode=True, sort_keys=False))
        # 2. valor em claro misturado a um arquivo cifrado
        doc = yaml.safe_load((seg / "backup.sops.yaml").read_text())
        doc["intruso"] = "em-claro"
        (seg / "backup.sops.yaml").write_text(yaml.safe_dump(doc))
        r = sh(SEGREDOS, "checar", self.tenant)
        self.assertEqual(r.returncode, 1)
        self.assertIn("nao esta cifrado", r.stderr)
        # 3. arquivo todo em claro
        (seg / "backup.sops.yaml").write_text("credencial-s3: abc\n")
        r = sh(SEGREDOS, "checar", self.tenant)
        self.assertIn("texto claro", r.stderr)
        # 4. arquivo fora do padrao
        (seg / "senhas.yaml").write_text("x: y\n")
        self.assertIn("fora do padrao", sh(SEGREDOS, "checar", self.tenant).stderr)

    def test_checar_recusa_destinatario_que_nao_e_age(self):
        self.definir("sops://backup/credencial-s3")
        arq = self.tenant / "segredos" / "backup.sops.yaml"
        doc = yaml.safe_load(arq.read_text())
        doc["sops"]["pgp"] = [{"fp": "ABCD", "enc": "x"}]
        arq.write_text(yaml.safe_dump(doc))
        self.assertIn("fora de age", sh(SEGREDOS, "checar", self.tenant).stderr)

    def test_editar_com_editor(self):
        self.definir("sops://backup/credencial-s3")
        editor = Path(self._tmp.name) / "editor.sh"
        editor.write_text('#!/bin/sh\nsed -i.bak "s/%s/editado-no-editor/" "$1"\n' % VALOR)
        editor.chmod(0o755)
        r = sh(SEGREDOS, "editar", self.tenant, "backup", env={**self.env, "EDITOR": str(editor)})
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.ler("sops://backup/credencial-s3").stdout, "editado-no-editor")

    def test_rotacao_de_destinatarios(self):
        self.definir("sops://backup/credencial-s3")
        nova = Path(self._tmp.name) / "guarda.agekey"
        pub2 = sh(SEGREDOS, "gerar-chave", nova).stdout.strip()
        self.assertEqual(sh(SEGREDOS, "iniciar", self.tenant, self.pub, pub2).returncode, 0)
        r = sh(SEGREDOS, "rotacionar", self.tenant, env=self.env)
        self.assertEqual(r.returncode, 0, r.stderr)
        # agora a chave da guarda dupla tambem decifra
        self.assertEqual(self.ler("sops://backup/credencial-s3", env={"SOPS_AGE_KEY_FILE": str(nova)}).stdout, VALOR)

    def test_segredo_nao_entra_no_pacote(self):
        import gerar_pacote as gp
        self.definir("sops://backup/credencial-s3")
        self.definir("sops://identidade/entra-cliente")
        saida = Path(self._tmp.name) / "pacote"
        r = gp.gerar(self.tenant, _util.CONFIG / "nucleo", saida, data_emissao="2026-01-15T12:00:00Z", com_renderizados=True)
        arq = saida / f"pacote-{r['hash']}.{r['formato']}"
        import io, tarfile
        tar = gp._zstd.decompress(arq.read_bytes()) if r["formato"] == "tar.zst" else __import__("gzip").decompress(arq.read_bytes())
        with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
            nomes = tf.getnames()
            todo = b"".join(tf.extractfile(m).read() for m in tf.getmembers() if m.isfile())
        self.assertFalse([n for n in nomes if "segredos" in n or "sops" in n])
        self.assertNotIn(VALOR.encode(), todo)
        self.assertNotIn(b"ENC[AES256_GCM", todo)

    def test_iniciar_recusa_chave_privada_no_lugar_da_publica(self):
        priv = [l for l in self.chave.read_text().splitlines() if l.startswith("AGE-SECRET-KEY")][0]
        r = sh(SEGREDOS, "iniciar", self.tenant, priv)
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn(priv, r.stderr + r.stdout)


if __name__ == "__main__":
    unittest.main()
