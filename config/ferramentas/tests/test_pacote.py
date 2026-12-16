import io
import tarfile
import unittest
from pathlib import Path

import _util  # noqa: F401
import gerar_pacote as gp

DATA = "2026-01-15T12:00:00Z"


class Pacote(unittest.TestCase):
    def setUp(self):
        self.t = _util.TenantTemporario()
        self.addCleanup(self.t.limpar)
        self.saida = self.t.raiz.parent / "saida"

    def gerar(self, nome="a", **kw):
        return gp.gerar(self.t.raiz, _util.NUCLEO, self.saida / nome, data_emissao=DATA, **kw)

    def test_mesma_entrada_mesmos_bytes(self):
        a, b = self.gerar("a"), self.gerar("b")
        self.assertEqual(a["hash"], b["hash"])
        self.assertEqual(Path(a["_saida"]).read_bytes(), Path(b["_saida"]).read_bytes())
        self.assertEqual(a["arquivo_sha256"], b["arquivo_sha256"])

    def test_entrada_diferente_hash_diferente(self):
        a = self.gerar("a")
        self.t.editar("tenant.yaml", lambda d: d["navegador"]["sites_liberados"].append("novo.gov.br"))
        b = self.gerar("b")
        self.assertNotEqual(a["hash"], b["hash"])

    def test_manifesto_tem_sha256_de_cada_arquivo_e_verifica(self):
        r = self.gerar()
        m = gp.verificar(Path(r["_saida"]))
        self.assertEqual(m["tenant"], "prefeitura-betim-exemplo")
        self.assertEqual(m["nucleo"]["versao"], "1.0.0")
        self.assertEqual(m["emitido_em"], "2026-01-15T12:00:00Z")
        self.assertEqual(m["valido_ate"], "2026-02-14T12:00:00Z")
        self.assertIn("orgao.json", m["arquivos"])
        self.assertIn("maquinas/bt-saude-0002.json", m["arquivos"])
        self.assertIn("secretarias/saude.json", m["arquivos"])
        self.assertTrue(all(len(h) == 64 for h in m["arquivos"].values()))
        self.assertEqual(sorted(m["politicas_pendentes"]), [
            "estacao/politicas/navegador/base.yaml", "estacao/politicas/perfis/atendimento-cidadao.yaml",
            "estacao/politicas/travas/base.yaml"])

    def test_tar_e_deterministico_e_sem_dados_do_autor(self):
        r = self.gerar()
        bruto = Path(r["_saida"]).read_bytes()
        tar = gp._zstd.decompress(bruto) if gp._zstd and r["formato"] == "tar.zst" else __import__("gzip").decompress(bruto)
        with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
            membros = tf.getmembers()
        self.assertEqual([m.name for m in membros], sorted(m.name for m in membros))
        for m in membros:
            self.assertEqual((m.uid, m.gid, m.uname, m.gname, m.mode), (0, 0, "", "", 0o644))
            self.assertEqual(m.mtime, 1768478400)

    def test_adulteracao_e_detectada(self):
        r = self.gerar()
        original = Path(r["_saida"])
        if r["formato"] == "tar.zst":
            tar = bytearray(gp._zstd.decompress(original.read_bytes()))
            tar[600] ^= 0xFF
            adulterado = original.with_name(original.name)  # mesmo nome, conteudo diferente
            adulterado.write_bytes(gp._zstd.compress(bytes(tar)))
        else:
            self.skipTest("sem zstd")
        with self.assertRaises(gp.ErroPacote):
            gp.verificar(adulterado)

    def test_ponteiro_do_canal_sem_assinatura(self):
        import json
        r = self.gerar(canal="dev")
        p = json.loads((self.saida / "a" / "canais" / "dev.json").read_text())
        self.assertEqual((p["canal"], p["pacote"], p["assinatura"]), ("dev", r["hash"], None))

    def test_tenant_invalido_nao_gera_pacote(self):
        self.t.editar("tenant.yaml", lambda d: d["travas"].update({"usb": "liberar"}))
        with self.assertRaises(gp.ErroPacote) as ctx:
            self.gerar()
        self.assertIn("nenhum pacote foi gerado", str(ctx.exception))
        self.assertFalse(self.saida.exists())

    def test_segredo_plantado_no_arquivo_de_politica_e_recusado(self):
        raiz = self.t.raiz
        for ref in ("navegador/base.yaml", "travas/base.yaml", "perfis/atendimento-cidadao.yaml"):
            arq = raiz / "estacao" / "politicas" / ref
            arq.parent.mkdir(parents=True, exist_ok=True)
            arq.write_text("ok: 1\n")
        (raiz / "estacao/politicas/navegador/base.yaml").write_text("chave: AKIAABCDEFGHIJKLMNOP\n")
        with self.assertRaises(gp.ErroPacote) as ctx:
            self.gerar(raiz_politicas=raiz)
        self.assertIn("chave de acesso AWS", str(ctx.exception))

    def test_politicas_embutidas_quando_existem(self):
        raiz = self.t.raiz
        for ref in ("navegador/base.yaml", "travas/base.yaml", "perfis/atendimento-cidadao.yaml"):
            arq = raiz / "estacao" / "politicas" / ref
            arq.parent.mkdir(parents=True, exist_ok=True)
            arq.write_text("ok: 1\n")
        m = gp.verificar(Path(self.gerar(raiz_politicas=raiz)["_saida"]))
        self.assertIn("estacao/politicas/travas/base.yaml", m["arquivos"])
        self.assertEqual(m["politicas_pendentes"], [])

    def test_segredo_plantado_no_tenant_impede_o_pacote(self):
        self.t.editar("tenant.yaml", lambda d: d["backup"].update({"senha": "plantada-123456"}))
        with self.assertRaises(gp.ErroPacote) as ctx:
            self.gerar()
        self.assertIn("campo sensivel", str(ctx.exception))

    def test_pacote_leva_so_referencia_sops(self):
        r = self.gerar()
        bruto = Path(r["_saida"]).read_bytes()
        # zstd embutido so existe no Python 3.14+; antes disso o pacote sai em tar.gz
        tar = gp._zstd.decompress(bruto) if str(r["_saida"]).endswith(".tar.zst") else bruto
        with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
            orgao = tf.extractfile("orgao.json").read().decode()
        self.assertIn("sops://backup/credencial-s3", orgao)
        self.assertNotIn("senha", orgao.lower())


if __name__ == "__main__":
    unittest.main()
