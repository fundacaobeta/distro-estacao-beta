"""Criterios de aceite de gestao/configuracao-como-codigo que o esquema, o validador e o gerador de pacote provam sem rede."""
import io
import json
import tarfile
import unittest
from pathlib import Path

import _util
import gerar_pacote as gp
import validar
from test_validar import Base, validar_tenant

DATA = "2026-01-15T12:00:00Z"


class TestEsquemaPublicadoComExemplos(Base):
    # CA1 gestao/configuracao-como-codigo (parcial)
    # Parcial: este teste prova o esquema, os tres portes validos (por edicao em memoria do `exemplo-betim`) e cinco
    # tenants invalidos que falham com mensagem em portugues. Os tres tenants publicados (`exemplo-p`, `exemplo-m`
    # e `exemplo-g`) sao validados, compostos e empacotados em `test_tenants_exemplo.py`.
    def _com_porte(self, porte, replicas):
        def f(d):
            d["porte"] = porte
            d["identidade"]["maquina"]["replicas"] = replicas
        return self.edita(f)

    def test_tres_portes_validos_e_cinco_invalidos_com_mensagem_em_portugues(self):
        from jsonschema import Draft202012Validator
        Draft202012Validator.check_schema(validar.carregar_esquema())
        self.assertEqual(validar_tenant(self.t).erros, [])
        for porte, replicas in (("P", 1), ("M", 2), ("G", 3)):
            with self.subTest(porte):
                self.assertEqual(self._com_porte(porte, replicas).erros, [])

        def invalido(editar, *trechos):
            t = _util.TenantTemporario()
            self.addCleanup(t.limpar)
            t.editar("tenant.yaml", editar)
            rel = validar_tenant(t)
            texto = "\n".join(rel.erros)
            self.assertFalse(rel.ok, trechos)
            for trecho in trechos:
                self.assertIn(trecho, texto)
            return texto

        textos = [
            invalido(lambda d: d.pop("dominio"), "obrigatorio(s) ausente(s): dominio"),
            invalido(lambda d: d.update({"inventado": 1}), "nao previsto(s) no esquema: inventado"),
            invalido(lambda d: d["uem"].update({"painel": "jumpcloud"}), "valor 'jumpcloud' invalido; aceitos:"),
            invalido(lambda d: d["travas"].update({"usb": "liberar"}), "tentou afrouxar a trava", "Uma trava so pode ser reforcada"),
            invalido(lambda d: d["backup"].update({"senha": "hunter2hunter2"}), "campo sensivel com valor em texto claro"),
        ]
        self.assertEqual(len(set(textos)), 5)
        for t in textos:  # nenhuma mensagem e so o texto cru do jsonschema em ingles
            self.assertNotIn("is a required property", t)
            self.assertNotIn("Additional properties", t)
            self.assertNotIn("is not one of", t)


def _ler_pacote(caminho):
    bruto = Path(caminho).read_bytes()
    tar = gp._zstd.decompress(bruto) if str(caminho).endswith(".tar.zst") else __import__("gzip").decompress(bruto)
    with tarfile.open(fileobj=io.BytesIO(tar)) as tf:
        return {m.name: tf.extractfile(m).read() for m in tf.getmembers() if m.isfile()}


class TestSegredoForaDoPacote(unittest.TestCase):
    # CA9 gestao/configuracao-como-codigo (parcial)
    # Parcial: nao ha `sops` nem `age` nesta maquina e o CI do runner nao roda aqui, entao nao se prova a
    # decifragem so no runner. O teste prova o resto: um `segredos/x.sops.yaml` no repositorio nao entra no
    # pacote, e um segredo plantado (no tenant ou numa politica) impede o pacote.
    def setUp(self):
        self.t = _util.TenantTemporario()
        self.addCleanup(self.t.limpar)
        self.saida = self.t.raiz.parent / "saida"
        (self.t.raiz / "segredos").mkdir()
        self.cifrado = "ENC[AES256_GCM,data:ZmFrZS1jaXBoZXJ0ZXh0,iv:abc,tag:def,type:str]"
        (self.t.raiz / "segredos" / "x.sops.yaml").write_text(
            f"credencial: {self.cifrado}\nsops:\n  age:\n    - recipient: age1exemplo\n", encoding="utf-8")

    def _pacote(self, **kw):
        return gp.gerar(self.t.raiz, _util.NUCLEO, self.saida, data_emissao=DATA, **kw)

    def test_arquivo_sops_do_repositorio_nao_entra_no_pacote(self):
        r = self._pacote()
        arquivos = _ler_pacote(r["_saida"])
        self.assertFalse([n for n in arquivos if "segredos" in n or n.endswith(".sops.yaml")], sorted(arquivos))
        todo = b"".join(arquivos.values())
        self.assertNotIn(self.cifrado.encode(), todo)
        self.assertNotIn(b"age1exemplo", todo)

    def test_segredo_plantado_no_tenant_impede_o_pacote(self):
        self.t.editar("tenant.yaml", lambda d: d["backup"].update({"senha": "plantada-9876543"}))
        with self.assertRaises(gp.ErroPacote):
            self._pacote()
        self.assertFalse(self.saida.exists())

    def test_segredo_plantado_em_politica_impede_o_pacote_e_so_a_referencia_sops_passa(self):
        for ref in ("navegador/base.yaml", "travas/base.yaml", "perfis/atendimento-cidadao.yaml"):
            arq = self.t.raiz / "estacao" / "politicas" / ref
            arq.parent.mkdir(parents=True, exist_ok=True)
            arq.write_text("ok: 1\n")
        limpo = self._pacote(raiz_politicas=self.t.raiz)  # sem segredo, passa
        self.assertIn(b"sops://backup/credencial-s3", _ler_pacote(limpo["_saida"])["orgao.json"])
        (self.t.raiz / "estacao/politicas/travas/base.yaml").write_text("token: AKIAABCDEFGHIJKLMNOP\n")
        with self.assertRaises(gp.ErroPacote) as ctx:
            self._pacote(raiz_politicas=self.t.raiz)
        self.assertIn("padrao de segredo", str(ctx.exception))


if __name__ == "__main__":
    unittest.main()
