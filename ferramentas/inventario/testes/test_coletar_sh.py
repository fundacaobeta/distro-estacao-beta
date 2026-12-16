"""Testa coletar.sh. So roda em Linux (precisa de /proc, /sys e sha256sum)."""
import json
import os
import platform
import shutil
import subprocess
import tempfile
import unittest

import _comum as c
import validar

SH = os.path.join(c.RAIZ, "coletar.sh")
FIX = os.path.join(c.AQUI, "fixtures")


def coletar(*args, env=None):
    e = dict(os.environ)
    e.update(env or {})
    p = subprocess.run(["bash", SH, "--stdout"] + list(args), capture_output=True, text=True, env=e, timeout=60)
    return p


@unittest.skipUnless(platform.system() == "Linux" and shutil.which("sha256sum"), "coletar.sh e so para Linux")
class TestColetarSh(unittest.TestCase):
    def test_saida_valida_no_esquema(self):
        p = coletar()
        self.assertEqual(p.returncode, 0, p.stderr)
        dado = json.loads(p.stdout)
        self.assertEqual(validar.validar_dado(dado), [])
        self.assertEqual(dado["esquema"], "beta.inventario/v1")
        self.assertEqual(dado["so"]["familia"], "linux")
        self.assertNotIn("hostname", dado)

    def test_nao_coleta_usuario_nem_hostname_por_padrao(self):
        p = coletar()
        usuario = os.environ.get("USER") or ""
        host = platform.node()
        if len(usuario) > 3:
            self.assertNotIn('"%s"' % usuario, p.stdout)
        if len(host) > 3:
            self.assertNotIn('"%s"' % host, p.stdout)

    def test_hostname_so_com_flag(self):
        dado = json.loads(coletar("--hostname").stdout)
        self.assertEqual(dado["hostname"], platform.node())

    def test_sem_mac(self):
        dado = json.loads(coletar("--sem-mac").stdout)
        self.assertTrue(all(r["mac"] is None for r in dado["rede"]))

    def test_grava_arquivo_nomeado_pelo_id(self):
        d = tempfile.mkdtemp(prefix="beta-inv-sh-")
        try:
            p = subprocess.run(["bash", SH, "--saida", d], capture_output=True, text=True, timeout=60)
            self.assertEqual(p.returncode, 0, p.stderr)
            arq = p.stdout.strip()
            self.assertTrue(os.path.isfile(arq))
            self.assertEqual(validar.main(["-q", d]), 0)
            with open(arq, encoding="utf-8") as f:
                self.assertEqual(os.path.basename(arq), json.load(f)["id_maquina"] + ".json")
        finally:
            shutil.rmtree(d, ignore_errors=True)

    def test_nivel_por_flags_em_fixtures(self):
        casos = {"core2-v1": 1, "nehalem-v2": 2, "haswell-v3": 3, "skylakex-v4": 4, "pentium4-32bits": 0}
        for nome, esperado in casos.items():
            with self.subTest(nome):
                p = coletar(env={"BETA_CPUINFO": os.path.join(FIX, "cpuinfo-%s.txt" % nome), "BETA_SEM_LDSO": "1"})
                dado = json.loads(p.stdout)
                self.assertEqual(dado["cpu"]["nivel_x86_64"], esperado)
                self.assertEqual(dado["cpu"]["nivel_metodo"], "flags")
                self.assertEqual(dado["cpu"]["nucleos_fisicos"], 2)
                self.assertEqual(dado["cpu"]["nucleos_logicos"], 2)
                self.assertEqual(validar.validar_dado(dado), [])

    def test_sse41_sem_sse42_continua_v1(self):
        # Core 2 (Wolfdale) tem SSE4.1 mas nao SSE4.2/POPCNT: nao e v2
        dado = json.loads(coletar(env={"BETA_CPUINFO": os.path.join(FIX, "cpuinfo-core2-v1.txt"), "BETA_SEM_LDSO": "1"}).stdout)
        self.assertFalse(dado["cpu"]["flags_nivel"]["v2"])

    @unittest.skipUnless(platform.machine() in ("x86_64", "AMD64"), "ld.so x86-64 so existe em maquina x86-64")
    def test_nivel_por_ldso_com_texto_de_fixture(self):
        p = coletar(env={"BETA_CPUINFO": os.path.join(FIX, "cpuinfo-haswell-v3.txt"),
                         "BETA_LDSO_SAIDA": os.path.join(FIX, "ldso-v3.txt")})
        dado = json.loads(p.stdout)
        self.assertEqual(dado["cpu"]["nivel_x86_64"], 3)
        self.assertEqual(dado["cpu"]["nivel_metodo"], "ld.so")
        self.assertEqual(dado["avisos"].count("ld.so_e_flags_divergem_ldso_3_flags_3"), 0)

    @unittest.skipUnless(platform.machine() in ("x86_64", "AMD64"), "ld.so x86-64 so existe em maquina x86-64")
    def test_divergencia_ldso_flags_gera_aviso(self):
        p = coletar(env={"BETA_CPUINFO": os.path.join(FIX, "cpuinfo-haswell-v3.txt"),
                         "BETA_LDSO_SAIDA": os.path.join(FIX, "ldso-v1.txt")})
        dado = json.loads(p.stdout)
        self.assertEqual(dado["cpu"]["nivel_x86_64"], 1)
        self.assertTrue(any(a.startswith("ld.so_e_flags_divergem") for a in dado["avisos"]))


if __name__ == "__main__":
    unittest.main()
