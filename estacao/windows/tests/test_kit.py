"""Testes do kit Windows. Sem rede, so biblioteca padrao. Uso: python3 -m unittest discover -s tests"""
import configparser
import datetime
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(AQUI, "respostas"))
sys.path.insert(0, os.path.join(AQUI, "gpo"))
import lgpo  # noqa: E402
import renderizar  # noqa: E402

NS = {"u": "urn:schemas-microsoft-com:unattend"}
VARS_PERMITIDAS = {
    "NOME_IMAGEM", "NOME_COMPUTADOR", "BLOB_INGRESSO", "FUSO_HORARIO",
    "SENHA_ADMIN_LOCAL", "JUSTIFICATIVA_ID", "DATA_SAIDA", "CHAVE_XP",
}


def caminho(*p):
    return os.path.join(AQUI, *p)


def le(*p):
    with open(caminho(*p), encoding="utf-8") as f:
        return f.read()


def componentes(raiz, passe):
    for s in raiz.findall("u:settings", NS):
        if s.get("pass") == passe:
            return {c.get("name"): c for c in s.findall("u:component", NS)}
    return {}


class TestAutounattend(unittest.TestCase):
    ARQS = ["autounattend-win11.xml", "autounattend-win10.xml", "unattend-win7.xml"]

    def carrega(self, nome):
        return ET.parse(caminho("respostas", nome)).getroot()

    # CA4 estacao/kit-windows
    def test_bem_formado_e_namespace(self):
        for nome in self.ARQS:
            raiz = self.carrega(nome)
            self.assertEqual(raiz.tag, "{urn:schemas-microsoft-com:unattend}unattend", nome)

    # CA4 estacao/kit-windows
    def test_passes_obrigatorios_10_11(self):
        for nome in self.ARQS[:2]:
            r = self.carrega(nome)
            wpe = componentes(r, "windowsPE")
            self.assertIn("Microsoft-Windows-Setup", wpe, nome)
            self.assertIn("Microsoft-Windows-International-Core-WinPE", wpe, nome)
            spec = componentes(r, "specialize")
            self.assertIn("Microsoft-Windows-UnattendedJoin", spec, nome)
            self.assertIn("Microsoft-Windows-Shell-Setup", spec, nome)
            oobe = componentes(r, "oobeSystem")["Microsoft-Windows-Shell-Setup"].find("u:OOBE", NS)
            for campo in ("HideEULAPage", "HideOnlineAccountScreens", "HideWirelessSetupInOOBE"):
                self.assertEqual(oobe.findtext("u:" + campo, namespaces=NS), "true", (nome, campo))

    # CA5 estacao/kit-windows
    def test_ingresso_por_provisionamento_sem_credenciais(self):
        # Ingresso offline (djoin): sem senha de administrador no arquivo.
        for nome in self.ARQS[:2]:
            r = self.carrega(nome)
            ident = componentes(r, "specialize")["Microsoft-Windows-UnattendedJoin"].find("u:Identification", NS)
            self.assertIsNotNone(ident.find("u:Provisioning/u:AccountData", NS), nome)
            self.assertIsNone(ident.find("u:Credentials", NS), nome)
            self.assertEqual(ident.findtext("u:Provisioning/u:AccountData", namespaces=NS), "@@BLOB_INGRESSO@@")

    # CA5 estacao/kit-windows
    def test_10_e_11_sem_senha_nem_conta_local(self):
        for nome in self.ARQS[:2]:
            r = self.carrega(nome)
            self.assertEqual(r.findall(".//u:Password", NS), [], nome)
            self.assertEqual(r.findall(".//u:UserAccounts", NS), [], nome)
            self.assertEqual(r.findall(".//u:ProductKey", NS), [], nome)

    def test_disco_e_imagem(self):
        for nome in self.ARQS[:2]:
            setup = componentes(self.carrega(nome), "windowsPE")["Microsoft-Windows-Setup"]
            tipos = [t.text for t in setup.findall(".//u:CreatePartition/u:Type", NS)]
            self.assertEqual(tipos, ["EFI", "MSR", "Primary"], nome)
            self.assertEqual(setup.findtext(".//u:MetaData/u:Value", namespaces=NS), "@@NOME_IMAGEM@@")
            self.assertEqual(setup.findtext("u:UserData/u:AcceptEula", namespaces=NS), "true")

    # CA5 estacao/kit-windows
    def test_sem_contorno_de_requisitos_ativo(self):
        # O contorno do Windows 11 so pode existir dentro de comentario (texto cru).
        for nome in self.ARQS:
            r = self.carrega(nome)
            for e in r.iter():
                if e.text:
                    self.assertNotIn("LabConfig", e.text, nome)
        self.assertIn("LabConfig", le("respostas", "autounattend-win11.xml"))  # documentado
        self.assertNotIn("LabConfig", le("respostas", "autounattend-win10.xml"))

    # CA6 estacao/kit-windows
    def test_win7_isolado(self):
        txt = le("respostas", "unattend-win7.xml")
        self.assertIn("NIVEL ISOLADO", txt)
        self.assertIn("@@DATA_SAIDA@@", txt)
        self.assertIn("@@JUSTIFICATIVA_ID@@", txt)
        r = self.carrega("unattend-win7.xml")
        self.assertEqual(r.findall(".//u:Credentials", NS), [])
        self.assertIsNone(re.search(r"BETA Agente|Instalar-BetaPosInstalacao", txt.split("-->")[1]))
        senha = r.find(".//u:AdministratorPassword/u:Value", NS).text
        self.assertEqual(senha, "@@SENHA_ADMIN_LOCAL@@")

    def test_variaveis_sao_so_as_documentadas(self):
        for nome in self.ARQS + ["winnt-xp.sif"]:
            usadas = set(renderizar.variaveis_do_modelo(le("respostas", nome)))
            self.assertFalse(usadas - VARS_PERMITIDAS, (nome, usadas - VARS_PERMITIDAS))
            cabecalho = le("respostas", nome).split("<unattend")[0] if nome.endswith(".xml") else le("respostas", nome)[:2000]
            for v in usadas:
                self.assertIn("@@%s@@" % v, cabecalho, "%s: variavel %s nao documentada no cabecalho" % (nome, v))


class TestXP(unittest.TestCase):
    def cfg(self):
        c = configparser.ConfigParser(interpolation=None, strict=False, comment_prefixes=(";",), allow_no_value=True)
        c.optionxform = str
        c.read_string(le("respostas", "winnt-xp.sif"))
        return c

    # CA6 estacao/kit-windows
    def test_secoes_e_campos_obrigatorios(self):
        c = self.cfg()
        for secao in ("Data", "Unattended", "GuiUnattended", "UserData", "Identification", "Networking", "GuiRunOnce"):
            self.assertIn(secao, c.sections())
        self.assertEqual(c["Unattended"]["UnattendMode"], "FullUnattended")
        self.assertEqual(c["Data"]["UnattendedInstall"], '"Yes"')
        self.assertEqual(c["GuiUnattended"]["AdminPassword"], '"@@SENHA_ADMIN_LOCAL@@"')
        self.assertEqual(c["UserData"]["ProductKey"], "@@CHAVE_XP@@")
        self.assertEqual(c["Identification"]["JoinWorkgroup"], "ISOLADO")

    # CA6 estacao/kit-windows
    def test_marcado_isolado_e_registra_saida(self):
        t = le("respostas", "winnt-xp.sif")
        self.assertIn("NIVEL ISOLADO", t)
        self.assertIn("aplicar-isolado.cmd xp @@DATA_SAIDA@@ @@JUSTIFICATIVA_ID@@", t)


class TestRenderizar(unittest.TestCase):
    VALORES = {
        "NOME_IMAGEM": "Windows 11 Pro", "NOME_COMPUTADOR": "PC-0001",
        "BLOB_INGRESSO": "QUJD", "FUSO_HORARIO": "E. South America Standard Time",
    }

    def test_renderiza_11_e_fica_bem_formado(self):
        txt = renderizar.renderiza(le("respostas", "autounattend-win11.xml"), self.VALORES)
        self.assertNotIn("@@", txt.split("<unattend")[1])
        ET.fromstring(txt.encode("utf-8"))

    # CA6 estacao/kit-windows
    def test_variavel_faltando_falha(self):
        v = dict(self.VALORES); del v["NOME_IMAGEM"]
        with self.assertRaises(renderizar.ErroRender):
            renderizar.renderiza(le("respostas", "autounattend-win11.xml"), v)

    # CA6 estacao/kit-windows
    def test_valor_vazio_falha(self):
        v = dict(self.VALORES, BLOB_INGRESSO="")
        with self.assertRaises(renderizar.ErroRender):
            renderizar.renderiza(le("respostas", "autounattend-win11.xml"), v)

    # CA6 estacao/kit-windows (senha com & e <; ver tambem CA2)
    def test_isolado_exige_data_no_futuro(self):
        base = {"NOME_IMAGEM": "W7", "NOME_COMPUTADOR": "X", "SENHA_ADMIN_LOCAL": "a&b<c", "FUSO_HORARIO": "UTC",
                "JUSTIFICATIVA_ID": "ISO-001", "DATA_SAIDA": "2027-06-30"}
        hoje = datetime.date(2026, 12, 15)
        txt = renderizar.renderiza(le("respostas", "unattend-win7.xml"), base, hoje=hoje, xml=True)
        ET.fromstring(txt.encode("utf-8"))  # senha com & e < foi escapada
        for ruim in ("2026-12-15", "2020-01-01", "amanha"):
            with self.assertRaises(renderizar.ErroRender):
                renderizar.renderiza(le("respostas", "unattend-win7.xml"), dict(base, DATA_SAIDA=ruim), hoje=hoje, xml=True)
        sem = {k: v for k, v in base.items() if k != "JUSTIFICATIVA_ID"}
        with self.assertRaises(renderizar.ErroRender):
            renderizar.renderiza(le("respostas", "unattend-win7.xml"), sem, hoje=hoje, xml=True)

    # CA2 estacao/kit-windows (R3, T24): o Windows 10 tambem exige justificativa e data de saida
    def test_win10_exige_justificativa_e_data(self):
        modelo = le("respostas", "autounattend-win10.xml")
        self.assertIn("@@DATA_SAIDA@@", modelo)
        self.assertIn("@@JUSTIFICATIVA_ID@@", modelo)
        base = dict(self.VALORES, NOME_IMAGEM="Windows 10 Pro",
                    JUSTIFICATIVA_ID="W10-001", DATA_SAIDA="2027-06-30")
        hoje = datetime.date(2026, 12, 15)
        txt = renderizar.renderiza(modelo, base, hoje=hoje, xml=True)
        ET.fromstring(txt.encode("utf-8"))
        self.assertIn("W10-001", txt)
        for faltando in ("JUSTIFICATIVA_ID", "DATA_SAIDA"):
            sem = {k: v for k, v in base.items() if k != faltando}
            with self.assertRaises(renderizar.ErroRender):
                renderizar.renderiza(modelo, sem, hoje=hoje, xml=True)
        with self.assertRaises(renderizar.ErroRender):
            renderizar.renderiza(modelo, dict(base, DATA_SAIDA="2026-12-15"), hoje=hoje, xml=True)

    # CA6 estacao/kit-windows
    def test_recusa_saida_dentro_de_repo_git(self):
        saida = caminho("respostas", "saida-teste.xml")
        rc = renderizar.main([caminho("respostas", "unattend-win7.xml"), saida, "--var", "X=1"])
        self.assertEqual(rc, 1)
        self.assertFalse(os.path.exists(saida))

    def test_grava_fora_do_repo_com_modo_0600(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertFalse(renderizar.dentro_de_repo_git(os.path.join(d, "x.xml")))
            saida = os.path.join(d, "Autounattend.xml")
            args = [caminho("respostas", "autounattend-win11.xml"), saida]
            for k, v in self.VALORES.items():
                args += ["--var", "%s=%s" % (k, v)]
            self.assertEqual(renderizar.main(args), 0)
            self.assertEqual(oct(os.stat(saida).st_mode & 0o777), "0o600")


class TestGpo(unittest.TestCase):
    def todos(self):
        d = caminho("gpo", "lgpo")
        return sorted(os.path.join(d, f) for f in os.listdir(d) if f.endswith(".txt"))

    # CA7 estacao/kit-windows
    def test_todos_os_lgpo_text_sao_validos(self):
        arquivos = self.todos()
        nomes = {os.path.basename(a) for a in arquivos}
        self.assertTrue({"chromium.txt", "usb.txt", "telemetria-minima.txt", "firewall.txt", "smb.txt"} <= nomes)
        for a in arquivos:
            with open(a, encoding="utf-8") as f:
                self.assertTrue(lgpo.le_lgpo(f.read(), a), a)

    # CA7 estacao/kit-windows
    def test_cobertura_das_politicas(self):
        todas = []
        for a in self.todos():
            todas += lgpo.le_lgpo(open(a, encoding="utf-8").read())
        achados = {(e["chave"], e["valor"]): e for e in todas}
        self.assertEqual(achados[("SYSTEM\\CurrentControlSet\\Services\\LanmanServer\\Parameters", "SMB1")]["dado"], 0)
        self.assertEqual(achados[("SYSTEM\\CurrentControlSet\\Services\\mrxsmb10", "Start")]["dado"], 4)
        self.assertEqual(achados[("SOFTWARE\\Policies\\Microsoft\\Windows\\RemovableStorageDevices", "Deny_All")]["dado"], 1)
        self.assertEqual(achados[("SOFTWARE\\Policies\\Microsoft\\Windows\\DataCollection", "AllowTelemetry")]["dado"], 0)
        for perfil in ("DomainProfile", "PrivateProfile", "PublicProfile"):
            ch = "SOFTWARE\\Policies\\Microsoft\\WindowsFirewall\\" + perfil
            self.assertEqual(achados[(ch, "EnableFirewall")]["dado"], 1)
            self.assertEqual(achados[(ch, "DefaultInboundAction")]["dado"], 1)
        self.assertEqual(achados[("SOFTWARE\\Policies\\Chromium", "DnsOverHttpsMode")]["dado"], "off")
        self.assertIn(("SOFTWARE\\Policies\\Chromium\\ExtensionInstallBlocklist", "1"), achados)

    # CA8 estacao/kit-windows (parte sem VM)
    def test_chromium_txt_e_gerado_do_json(self):
        with open(caminho("gpo", "chromium", "politicas-minimas.json"), encoding="utf-8") as f:
            pol = json.load(f)
        gerado = lgpo.escreve_lgpo(lgpo.de_chromium(pol, "SOFTWARE\\Policies\\Chromium"))
        self.assertEqual(gerado, le("gpo", "lgpo", "chromium.txt"), "regenere: python3 gpo/lgpo.py chromium-json ...")

    def test_chromium_chave_de_outro_navegador_e_tipos(self):
        pol = {"A": True, "B": 3, "C": "x", "D": ["u", "v"], "E": {"k": [1]}}
        e = lgpo.de_chromium(pol, "SOFTWARE\\Policies\\Microsoft\\Edge")
        t = {(x["chave"], x["valor"]): (x["tipo"], x["dado"]) for x in e}
        self.assertEqual(t[("SOFTWARE\\Policies\\Microsoft\\Edge", "A")], ("DWORD", 1))
        self.assertEqual(t[("SOFTWARE\\Policies\\Microsoft\\Edge", "B")], ("DWORD", 3))
        self.assertEqual(t[("SOFTWARE\\Policies\\Microsoft\\Edge\\D", "2")], ("SZ", "v"))
        self.assertEqual(t[("SOFTWARE\\Policies\\Microsoft\\Edge", "E")], ("SZ", '{"k":[1]}'))

    def test_ida_e_volta(self):
        txt = le("gpo", "lgpo", "usb.txt")
        e = lgpo.le_lgpo(txt)
        self.assertEqual(lgpo.le_lgpo(lgpo.escreve_lgpo(e)), e)

    # CA8 estacao/kit-windows (parte sem VM)
    def test_samba_json(self):
        itens = lgpo.para_samba(lgpo.le_lgpo(le("gpo", "lgpo", "smb.txt")))
        self.assertTrue(all(set(i) == {"keyname", "valuename", "class", "type", "data"} for i in itens))
        self.assertTrue(all(i["class"] == "MACHINE" and i["type"] == "REG_DWORD" for i in itens))
        r = subprocess.run([sys.executable, caminho("gpo", "lgpo.py"), "samba-json", caminho("gpo", "lgpo", "smb.txt")],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(json.loads(r.stdout), itens)

    def test_lgpo_invalido_falha(self):
        for ruim in ("Machine\nA\nB\nDWORD:1\n", "Computer\nA\nB\nDWORD:x\n", "Computer\nA\nB\n", "Computer\nA\nB\nDWORD:4294967296\n", "Computer\nA\nB\nBIN:1\n"):
            with self.assertRaises(lgpo.ErroLgpo, msg=ruim):
                lgpo.le_lgpo(ruim)

    def test_modelo_de_seguranca(self):
        c = configparser.ConfigParser(interpolation=None, strict=False)
        c.optionxform = str
        c.read_string(le("gpo", "seguranca", "contas-locais.inf"))
        self.assertEqual(c["Version"]["signature"], '"$CHICAGO$"')
        self.assertEqual(c["System Access"]["EnableGuestAccount"].strip(), "0")
        self.assertGreaterEqual(int(c["System Access"]["MinimumPasswordLength"]), 12)
        self.assertEqual(c["Registry"]["MACHINE\\System\\CurrentControlSet\\Control\\Lsa\\LmCompatibilityLevel"], "4,5")

    # CA9 estacao/kit-windows (parte sem VM)
    def test_applocker_so_auditoria(self):
        r = ET.parse(caminho("gpo", "applocker", "auditoria.xml")).getroot()
        cols = r.findall("RuleCollection")
        self.assertTrue(cols)
        for c in cols:
            self.assertEqual(c.get("EnforcementMode"), "AuditOnly", c.get("Type"))
            for regra in c:
                self.assertEqual(regra.get("Action"), "Allow")
        ids = [x.get("Id") for x in r.iter("FilePathRule")]
        self.assertEqual(len(ids), len(set(ids)))
        for i in ids:
            self.assertRegex(i, r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


class TestLegado(unittest.TestCase):
    # CA10 estacao/kit-windows (parte sem VM)
    def test_reg_tem_cabecalho_e_hex_bem_formado(self):
        d = caminho("gpo", "legado")
        regs = [f for f in os.listdir(d) if f.endswith(".reg")]
        self.assertEqual(sorted(regs), ["isolado-comum.reg", "isolado-win7.reg", "srp-win7-xp.reg"])
        for f in regs:
            linhas = le("gpo", "legado", f).splitlines()
            self.assertEqual(linhas[0], "Windows Registry Editor Version 5.00", f)
            for l in linhas:
                if l.startswith("["):
                    self.assertTrue(l.startswith("[HKEY_LOCAL_MACHINE\\") and l.endswith("]"), (f, l))
                m = re.match(r'^"[^"]+"=hex\(2\):(.*)$', l)
                if m:
                    b = m.group(1).split(",")
                    self.assertTrue(all(re.match(r"^[0-9a-f]{2}$", x) for x in b), (f, l))
                    self.assertEqual(b[-2:], ["00", "00"], (f, l))
                    self.assertEqual(len(b) % 2, 0)

    # CA10 estacao/kit-windows (parte sem VM)
    def test_win7_desliga_smb1_e_xp_nao_promete(self):
        self.assertIn('"SMB1"=dword:00000000', le("gpo", "legado", "isolado-win7.reg"))
        cmd = le("gpo", "legado", "aplicar-isolado.cmd")
        xp = cmd.split(":xp")[1].split(":srp")[0]
        self.assertNotIn("isolado-win7.reg", xp)
        self.assertIn("SMBv1", xp)

    def test_cmd_exige_justificativa_e_data(self):
        cmd = le("gpo", "legado", "aplicar-isolado.cmd")
        self.assertIn('if "%SAIDA%"=="" goto uso', cmd)
        self.assertIn('if "%JUST%"=="" goto uso', cmd)
        self.assertIn("DataSaida", cmd)
        self.assertIn("JustificativaId", cmd)

    def test_srp_tem_aviso_sem_auditoria(self):
        self.assertIn("NAO TEM modo auditoria", le("gpo", "legado", "srp-win7-xp.reg"))


class TestRepositorio(unittest.TestCase):
    PROIBIDAS = {".iso", ".wim", ".esd", ".exe", ".msi", ".cab", ".dll", ".zip", ".img", ".vhd", ".vhdx", ".pol"}

    # CA3 estacao/kit-windows
    def test_sem_midia_nem_binario(self):
        for raiz, _, fs in os.walk(AQUI):
            for f in fs:
                self.assertNotIn(os.path.splitext(f)[1].lower(), self.PROIBIDAS, os.path.join(raiz, f))
                self.assertLess(os.path.getsize(os.path.join(raiz, f)), 200 * 1024, f)

    # CA3 estacao/kit-windows
    def test_sem_segredos_nem_chaves(self):
        chave = re.compile(r"\b[A-Z0-9]{5}(-[A-Z0-9]{5}){4}\b")
        for raiz, _, fs in os.walk(AQUI):
            for f in fs:
                if f.endswith((".pyc",)) or "__pycache__" in raiz:
                    continue
                with open(os.path.join(raiz, f), encoding="utf-8") as fh:
                    t = fh.read()
                self.assertIsNone(chave.search(t), "parece chave de produto em " + f)
                self.assertIsNone(re.search(r"(?i)\b(token|secret)\b\s*[:=]\s*\S{12,}", t), f)

    def test_caminhos_absolutos_de_maquina_nao_aparecem(self):
        for raiz, _, fs in os.walk(AQUI):
            if "__pycache__" in raiz or raiz.endswith("tests"):
                continue
            for f in fs:
                t = open(os.path.join(raiz, f), encoding="utf-8").read()
                self.assertNotIn("/Users/", t, f)
                self.assertNotRegex(t, r"(?<![\w.])/tmp/", f)

    def test_nomes_ascii(self):
        for raiz, ds, fs in os.walk(AQUI):
            for n in ds + fs:
                n.encode("ascii")

    def test_scripts_ps1_usam_whatif_e_param_obrigatorio(self):
        t = le("scripts", "Instalar-BetaPosInstalacao.ps1")
        self.assertIn("SupportsShouldProcess", t)
        self.assertIn("Mandatory", t)
        self.assertNotIn("Invoke-Expression", t)


if __name__ == "__main__":
    unittest.main()
