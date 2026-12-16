import contextlib
import io
import json
import os
import unittest

import _comum as c
import validar


def valido():
    ms = c.gerar_sinteticos.gerar(3, 1)
    m = {k: v for k, v in ms[0].items() if not k.startswith("_")}
    return m


class TestValidar(unittest.TestCase):
    def test_sintetico_valido(self):
        self.assertEqual(validar.validar_dado(valido()), [])

    def test_sintetico_e_fixture_ps1(self):
        with open(os.path.join(c.AQUI, "fixtures", "ps1-linux-parcial.json"), encoding="utf-8") as f:
            self.assertEqual(validar.validar_dado(json.load(f)), [])

    def test_falta_campo_obrigatorio(self):
        m = valido(); del m["cpu"]
        self.assertTrue(any("cpu" in e for e in validar.validar_dado(m)))

    def test_campo_pessoal_nao_previsto_e_rejeitado(self):
        m = valido(); m["usuario"] = "fulano"
        self.assertTrue(any("usuario" in e for e in validar.validar_dado(m)))

    def test_tipos_e_limites(self):
        m = valido(); m["cpu"]["nivel_x86_64"] = 5
        self.assertTrue(validar.validar_dado(m))
        m = valido(); m["ram_mb"] = "4096"
        self.assertTrue(validar.validar_dado(m))
        m = valido(); m["rede"][0]["mac"] = "AA-BB"
        self.assertTrue(validar.validar_dado(m))
        m = valido(); m["esquema"] = "beta.inventario/v2"
        self.assertTrue(validar.validar_dado(m))

    def test_cli_codigo_de_saida(self):
        d, _ = c.dataset(20, 5)
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(validar.main(["-q", d]), 0)
        ruim = os.path.join(d, "ruim.json")
        with open(ruim, "w") as f:
            f.write("{}")
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(validar.main(["-q", d]), 1)
        finally:
            os.remove(ruim)

    def test_confere_com_jsonschema_se_instalado(self):
        try:
            import jsonschema  # noqa: F401
        except ImportError:
            self.skipTest("pacote jsonschema nao instalado (opcional)")
        esq = validar.carregar_esquema()
        jsonschema.Draft202012Validator.check_schema(esq)
        ruins = []
        casos = [valido()]
        m = valido(); del m["cpu"]; casos.append(m)
        m = valido(); m["usuario"] = "x"; casos.append(m)
        m = valido(); m["cpu"]["nivel_x86_64"] = 9; casos.append(m)
        m = valido(); m["firmware"] = "EFI"; casos.append(m)
        for caso in casos:
            if bool(validar.validar_dado(caso, esq)) != bool(validar.validar_com_jsonschema(caso, esq)):
                ruins.append(caso)
        self.assertEqual(ruins, [])


if __name__ == "__main__":
    unittest.main()
