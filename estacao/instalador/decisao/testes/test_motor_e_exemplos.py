"""Exemplos em dia, catalogo intocado, varredura de segredos e o motor em modo dry-run (sem Docker)."""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import sinteticos as S
from _comum import CAT, CATALOGO_PADRAO, DATA, RAIZ, TENANT_EXEMPLO
from beta_decisao.validar import validar_manifesto

DIR_INSTALADOR = RAIZ / "estacao" / "instalador"
EXEMPLOS = DIR_INSTALADOR / "decisao" / "exemplos"
INSTALAR = DIR_INSTALADOR / "motor" / "instalar.sh"
PLAN = DIR_INSTALADOR / "decisao" / "beta_plan.py"


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


class TestExemplos(unittest.TestCase):
    def test_exemplos_versionados_estao_em_dia(self):
        sys.path.insert(0, str(EXEMPLOS))
        import gerar
        for nome, texto in gerar.gerar().items():
            with self.subTest(nome):
                self.assertEqual((EXEMPLOS / nome).read_text(encoding="utf-8"), texto,
                                 "rode exemplos/gerar.py para regenerar")

    def test_manifesto_de_exemplo_e_valido(self):
        m = json.loads((EXEMPLOS / "manifesto-exemplo.json").read_text())
        self.assertEqual(validar_manifesto(m, CAT), [])

    def test_catalogo_nao_e_editado(self):
        antes = (sha(CATALOGO_PADRAO), os.stat(CATALOGO_PADRAO).st_mtime_ns)
        for pid in CAT.perfis:
            from _comum import planejar
            planejar(S.maquina(), pid)
        self.assertEqual((sha(CATALOGO_PADRAO), os.stat(CATALOGO_PADRAO).st_mtime_ns), antes)

    def test_varredura_de_segredos(self):
        padroes = [
            re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
            re.compile(r"pbkdf2-sha256\$\d+\$[0-9a-f]{32}\$[0-9a-f]{64}"),   # derivado de PIN real
            re.compile(r"(?i)\b(password|senha|token|secret)\s*[:=]\s*[\"']?[A-Za-z0-9+/_-]{8,}"),
            re.compile(r"AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{30,}"),
        ]
        for arq in DIR_INSTALADOR.rglob("*"):
            if not arq.is_file() or "__pycache__" in arq.parts or arq.suffix in (".pyc", ".img", ".tar"):
                continue
            if arq.name == "test_motor_e_exemplos.py":
                continue  # este arquivo contem os proprios padroes
            texto = arq.read_text(encoding="utf-8", errors="ignore")
            for p in padroes:
                with self.subTest("%s %s" % (arq.name, p.pattern[:20])):
                    self.assertIsNone(p.search(texto), "possivel segredo em %s" % arq)


@unittest.skipUnless(shutil.which("bash"), "precisa de bash (politicas/instalar.sh)")
class TestMotorDryRun(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.m = Path(self.tmp.name, "m.json")
        shutil.copy(EXEMPLOS / "manifesto-exemplo.json", self.m)

    def tearDown(self):
        self.tmp.cleanup()

    def instalar(self, *args, manifesto=None):
        env = {**os.environ, "PY": sys.executable}
        return subprocess.run(["sh", str(INSTALAR), "--manifesto", str(manifesto or self.m), *args],
                              capture_output=True, text=True, env=env, cwd=self.tmp.name)

    def test_sem_assinatura_e_recusado(self):
        r = self.instalar()
        self.assertEqual(r.returncode, 5, r.stderr)
        self.assertIn("sem assinatura", r.stderr)

    def test_dry_run_prepara_tudo_e_nao_roda_bootc(self):
        destino = Path(self.tmp.name, "raiz")
        r = self.instalar("--aceitar-sem-assinatura", "--dry-run", "--tenant", str(TENANT_EXEMPLO),
                          "--maquina-id", "bt-edu-0001", "--destino", str(destino))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("bootc install to-disk --filesystem xfs", r.stdout)
        self.assertIn("o bootc nao foi executado", r.stdout)
        # politica da edicao escolar e pacote do tenant aplicados pelas interfaces existentes
        self.assertTrue((destino / "etc" / "chromium" / "policies" / "managed").is_dir())
        self.assertTrue(list((destino / "var" / "lib" / "estacao-beta" / "pacote").glob("pacote-*.tar.*")))
        cfg = json.loads((destino / "etc" / "estacao-beta" / "config-composta.json").read_text())
        self.assertIsInstance(cfg, dict)
        # perfil gravado no inventario, sem serial
        reg = json.loads((destino / "var" / "lib" / "estacao-beta" / "inventario" / "perfil.json").read_text())
        man = json.loads(self.m.read_text())
        self.assertEqual((reg["perfil"], reg["edicao"], reg["hash_configuracao"]),
                         ("escola", "escolar", man["hash_configuracao"]))
        self.assertNotIn("EXEMPLO-EDU", json.dumps(reg))
        inst = destino / "etc" / "estacao-beta" / "instalacao.json"
        self.assertEqual(inst.read_bytes(), self.m.read_bytes())
        # selo sha256 do arquivo e modos (manifesto e selo 0644, configuracao composta 0600)
        import hashlib, stat
        selo = (destino / "etc" / "estacao-beta" / "instalacao.sha256").read_text().split()[0]
        self.assertEqual(selo, hashlib.sha256(self.m.read_bytes()).hexdigest())
        modo = lambda p: stat.S_IMODE(p.stat().st_mode)
        self.assertEqual(modo(inst), 0o644)
        self.assertEqual(modo(destino / "etc" / "estacao-beta" / "instalacao.sha256"), 0o644)
        self.assertEqual(modo(destino / "etc" / "estacao-beta" / "config-composta.json"), 0o600)
        self.assertIn("entregar.sh", r.stdout)
        self.assertIn("etc/estacao-beta/instalacao.json", r.stdout)

    def test_dry_run_sem_destino_limpa_o_temporario(self):
        antes = set(Path(os.environ.get("TMPDIR", "/tmp")).glob("beta-instalador-??????"))
        r = self.instalar("--aceitar-sem-assinatura")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        depois = set(Path(os.environ.get("TMPDIR", "/tmp")).glob("beta-instalador-??????"))
        self.assertEqual(antes, depois)

    def test_manifesto_adulterado_e_recusado(self):
        m = json.loads(self.m.read_text()); m["configuracao"]["modulos"].append("dicom")
        self.m.write_text(json.dumps(m))
        r = self.instalar("--aceitar-sem-assinatura")
        self.assertEqual(r.returncode, 1)
        self.assertIn("invalido ou adulterado", r.stderr)

    def test_bloqueio_impede_instalar(self):
        from _comum import planejar
        ruim = planejar(S.maquina(ram_mb=900), "portaria", base="fedora-bootc")
        arq = Path(self.tmp.name, "ruim.json"); arq.write_text(json.dumps(ruim))
        r = self.instalar("--aceitar-sem-assinatura", manifesto=arq)
        self.assertEqual(r.returncode, 3)
        self.assertIn("ram_abaixo_do_minimo", r.stderr)

    def test_assinado_sem_verificador_e_recusado(self):
        m = json.loads(self.m.read_text())
        m["assinatura"].update(estado="assinado", valor="ZmFrZQ==")
        self.m.write_text(json.dumps(m))
        r = self.instalar("--aceitar-sem-assinatura")
        self.assertEqual(r.returncode, 5)
        self.assertIn("BETA_VERIFICADOR_ASSINATURA", r.stderr)

    def _debian(self):
        from _comum import planejar
        m = planejar(S.maquina(), "administrativo", base="debian")
        arq = Path(self.tmp.name, "deb.json"); arq.write_text(json.dumps(m))
        return arq

    def test_debian_dry_run_gera_o_preseed_do_manifesto(self):
        arq = self._debian()
        saida = Path(self.tmp.name, "preseed.cfg")
        r = self.instalar("--aceitar-sem-assinatura", "--dry-run", "--preseed-saida", str(saida), manifesto=arq)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("preseed do Debian 13 gerado do manifesto", r.stdout)
        self.assertIn("preseed/late_command", r.stdout)
        txt = saida.read_text()
        self.assertTrue(txt.startswith("#_preseed_V1"))
        self.assertIn(json.loads(arq.read_text())["hash_configuracao"], txt)
        self.assertNotIn("bootc", r.stdout.split("preseed do Debian 13")[1])

    def test_debian_so_tem_dry_run(self):
        r = self.instalar("--aceitar-sem-assinatura", "--loopback", str(Path(self.tmp.name, "x.img")), manifesto=self._debian())
        self.assertEqual(r.returncode, 6)
        self.assertFalse(Path(self.tmp.name, "x.img").exists())

    def test_executar_exige_confirmacao_do_disco(self):
        r = self.instalar("--aceitar-sem-assinatura", "--executar", "--disco", "/dev/sdz", "--confirmo-apagar", "/dev/sdy")
        self.assertEqual(r.returncode, 2)


if __name__ == "__main__":
    unittest.main()
