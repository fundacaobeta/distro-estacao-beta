#!/usr/bin/env python3
"""Criterios de aceite de estacao/navegador-gerenciado, estacao/travas-shadow-ti e estacao/politicas-da-estacao
que as politicas, os avaliadores existentes e o render.py permitem provar sem Docker, sem rede e sem privilegio.

Quando o criterio fala de VM, de Chromium real ou de `nft` real, o teste prova so o que o arquivo de politica
declara e a marca leva `(parcial)`. Nada aqui toca em /etc, em disco real ou na rede.

Uso: test_criterios.py   (unittest; sai com 1 se algum teste falhar)
"""
import glob
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from itertools import permutations

POL = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
REPO = os.path.abspath(os.path.join(POL, "..", ".."))
ENV = os.path.join(POL, "chromium/exemplo.env")
EDICOES = ("lite", "comum", "escolar")
_cache = {}


def ler(caminho):
    with open(caminho, encoding="utf-8", errors="replace") as f:
        return f.read()


def rodar(*cmd, **kw):
    return subprocess.run(list(cmd), capture_output=True, text=True, **kw)


def linhas_do_avaliador(script, raiz):
    """Linhas OK/FALHA de um avaliador existente (executado uma vez por processo)."""
    chave = (script, raiz)
    if chave not in _cache:
        r = rodar(sys.executable, script, raiz)
        _cache[chave] = (r.returncode, [l for l in r.stdout.splitlines() if l.startswith(("OK", "FALHA"))])
    return _cache[chave]


def avaliador_politicas():
    return linhas_do_avaliador(os.path.join(POL, "testes/validar_estatico.py"), POL)


def avaliador_rede():
    return linhas_do_avaliador(os.path.join(POL, "rede/testes/validar_estatico.py"), os.path.join(POL, "rede"))


def avaliador_eventos():
    return linhas_do_avaliador(os.path.join(POL, "eventos/testes/validar_estatico.py"), os.path.join(POL, "eventos"))


class Avaliadores(unittest.TestCase):
    def exige(self, avaliador, padrao, minimo=1):
        """Pelo menos `minimo` linhas OK casam com `padrao`; nenhuma linha FALHA casa; o avaliador inteiro saiu com 0."""
        rc, linhas = avaliador()
        falhas = [l for l in linhas if l.startswith("FALHA")]
        self.assertEqual(falhas, [], falhas[:3])
        self.assertEqual(rc, 0)
        achadas = [l for l in linhas if l.startswith("OK") and re.search(padrao, l)]
        self.assertGreaterEqual(len(achadas), minimo, f"o avaliador nao tem verificacao para /{padrao}/ ({len(achadas)} < {minimo})")
        return achadas


# --------------------------------------------------------------------------------------- render do navegador
def renderizar(edicao, extra_env=None):
    d = tempfile.mkdtemp(prefix="beta-crit-")
    env = dict(os.environ)
    for k in [k for k in env if k.startswith("BETA_")]:
        del env[k]
    env.update(extra_env or {})
    r = rodar(sys.executable, os.path.join(POL, "chromium/render.py"), "--edicao", edicao, "--vars", ENV, "--saida", d, env=env)
    assert r.returncode == 0, r.stderr
    return d


def politicas(saida):
    efetivas = {}
    for p in sorted(glob.glob(os.path.join(saida, "managed", "*.json"))):
        efetivas.update(json.loads(ler(p)))
    return efetivas


class Navegador(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.dirs = {e: renderizar(e) for e in EDICOES}
        cls.pol = {e: politicas(d) for e, d in cls.dirs.items()}

    @classmethod
    def tearDownClass(cls):
        for d in cls.dirs.values():
            shutil.rmtree(d, ignore_errors=True)

    # CA4 estacao/navegador-gerenciado (parcial)
    # Parcial: `chrome://policy` sem erro e a tela de configuracao pedem Chromium real (contêiner). O teste prova
    # `DnsOverHttpsMode = off` nas tres edicoes e que a politica sai como OBRIGATORIA (pasta `managed`, nunca
    # `recommended`), que o usuario nao consegue mudar pela interface.
    def test_doh_desligado_como_politica_obrigatoria(self):
        for e in EDICOES:
            with self.subTest(e):
                self.assertEqual(self.pol[e]["DnsOverHttpsMode"], "off")
                self.assertFalse(os.path.exists(os.path.join(self.dirs[e], "recommended")))
        destino = tempfile.mkdtemp(prefix="beta-crit-inst-")
        try:
            r = rodar("bash", os.path.join(POL, "instalar.sh"), "--edicao", "comum", "--destino", destino)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertTrue(os.path.isfile(os.path.join(destino, "etc/chromium/policies/managed/20-rede-e-privacidade.json")))
            self.assertFalse(glob.glob(os.path.join(destino, "etc/chromium/policies/recommended/*")))
        finally:
            shutil.rmtree(destino, ignore_errors=True)

    # CA5 estacao/navegador-gerenciado (parcial)
    # Parcial: abrir o navegador pela primeira vez e tentar remover o tema pedem Chromium real. O teste prova o que
    # as politicas e o initial_preferences declaram: pagina inicial da Beta, favoritos gerenciados e tema instalado
    # a forca (extensao de tema em `ExtensionInstallForcelist`, que o usuario nao remove).
    def test_primeira_execucao_pagina_inicial_favoritos_e_tema_forcado(self):
        home = "https://intranet.exemplo.gov.br/"
        for e in EDICOES:
            p = self.pol[e]
            with self.subTest(e):
                self.assertEqual(p["HomepageLocation"], home)
                self.assertFalse(p["HomepageIsNewTabPage"])
                self.assertEqual((p["RestoreOnStartup"], p["RestoreOnStartupURLs"]), (4, [home]))
                self.assertGreater(len(p["ManagedBookmarks"]), 1)
                self.assertTrue(all(b.get("url", "").startswith("https://") for b in p["ManagedBookmarks"][1:]))
                self.assertEqual(p["ExtensionInstallForcelist"], ["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa;https://extensoes.exemplo.gov.br/tema-beta/update.xml"])
                self.assertIn("theme", p["ExtensionAllowedTypes"])
                prefs = json.loads(ler(os.path.join(self.dirs[e], "initial_preferences")))
                self.assertEqual((prefs["homepage"], prefs["first_run_tabs"]), (home, [home]))
        tema = json.loads(ler(os.path.join(POL, "chromium/tema/manifest.json")))
        self.assertIn("theme", tema)

    # CA6 estacao/navegador-gerenciado (parcial)
    # Parcial: a instalacao real so se prova no Chromium. Para extensoes o teste prova a lista de bloqueio total
    # (`*`) com a unica excecao do tema e que so entra o que o tenant permite. Para PWA prova que so o catalogo
    # vira `WebAppInstallForceList`. Nao prova que uma PWA fora da lista seja barrada: nenhuma politica renderizada
    # a bloqueia, e isso so um navegador responde.
    def test_extensao_fora_do_catalogo_e_barrada_e_so_o_catalogo_de_web_apps_entra(self):
        for e in EDICOES:
            p = self.pol[e]
            with self.subTest(e):
                self.assertEqual(p["ExtensionInstallBlocklist"], ["*"])
                self.assertEqual(p["ExtensionInstallAllowlist"], [])
                self.assertTrue(p["BlockExternalExtensions"])
                self.assertEqual(p["ExtensionAllowedTypes"], ["extension", "theme"])
                self.assertNotIn("WebAppInstallForceList", p)
        com = politicas(renderizar("comum", {"BETA_EXT_PERMITIDAS": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb", "BETA_WEBAPPS": "m365"}))
        self.assertEqual(com["ExtensionInstallAllowlist"], ["bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"])
        catalogo = json.loads(ler(os.path.join(POL, "chromium/catalogo-webapps.json")))
        self.assertEqual(com["WebAppInstallForceList"], catalogo["m365"])
        self.assertEqual(rodar(sys.executable, os.path.join(POL, "chromium/render.py"), "--edicao", "comum", "--vars", ENV,
                               "--saida", tempfile.mkdtemp(), env=dict(os.environ, BETA_WEBAPPS="inexistente")).returncode, 1)

    # CA8 estacao/navegador-gerenciado (parcial)
    # Parcial: "em VM" e "o site abre" pedem Chromium. O teste prova o que a politica diz: na Escolar o modo
    # anonimo e bloqueado e toda URL fora da lista de permissao cai em `URLBlocklist: *`; na Comum o modo anonimo e
    # permitido e nao ha bloqueio total.
    def test_escolar_bloqueia_anonimo_e_site_fora_da_lista_e_comum_nao(self):
        esc, com = self.pol["escolar"], self.pol["comum"]
        self.assertEqual(esc["IncognitoModeAvailability"], 1)
        self.assertEqual(com["IncognitoModeAvailability"], 0)
        self.assertIn("*", esc["URLBlocklist"])
        self.assertNotIn("*", com["URLBlocklist"])
        self.assertTrue({"gov.br", "exemplo.edu.br"} <= set(esc["URLAllowlist"]))
        self.assertNotIn("site-fora-da-lista.example.org", esc["URLAllowlist"])
        self.assertNotIn("URLAllowlist", com)

    # CA9 estacao/navegador-gerenciado (parcial)
    # Parcial: o texto cobre tambem "site legado fora do catalogo aparece como pendencia", que depende do
    # catalogo de compatibilidade (aplicativos/compatibilidade-windows). O teste prova a primeira parte: nenhuma
    # definicao de imagem das tres edicoes instala o pacote do Firefox.
    def test_nenhuma_imagem_instala_firefox(self):
        arquivos = [p for p in glob.glob(os.path.join(REPO, "estacao/imagens/**/*"), recursive=True)
                    if os.path.isfile(p) and re.search(r"Containerfile|mkosi|\.(conf|list|txt|yaml|sh)$", p) and "/saida/" not in p and "/resultados/" not in p]
        self.assertTrue(any("Containerfile.comum" in p for p in arquivos))
        achados = []
        for p in arquivos:
            for n, l in enumerate(ler(p).splitlines(), 1):
                if re.search(r"firefox", l, re.I) and not l.lstrip().startswith("#"):
                    achados.append(f"{os.path.relpath(p, REPO)}:{n}: {l.strip()[:80]}")
        self.assertEqual(achados, [])

    # CA11 estacao/navegador-gerenciado (parcial)
    # Parcial: "usuario comum nao consegue gravar" depende do dono root do /etc, que so existe numa instalacao
    # real. O teste prova o arquivo de origem (cada chave com camada e arquivo, e o arquivo realmente a contem)
    # e que a instalacao deixa os arquivos de politica sem bit de escrita para grupo e outros.
    def test_arquivo_de_origem_lista_a_camada_de_cada_chave_e_arquivos_nao_gravaveis(self):
        for e in EDICOES:
            origem = json.loads(ler(os.path.join(self.dirs[e], "navegador.origem.json")))["politicas"]
            self.assertEqual(set(origem), set(self.pol[e]), e)
            for chave, o in origem.items():
                self.assertIn(o["camada"], ("camada-comum", f"edicoes/{e}", f"edicao-{e}", f"edicao:{e}", e), (e, chave, o))
                self.assertIn(chave, json.loads(ler(os.path.join(self.dirs[e], "managed", o["arquivo"]))))
        destino = tempfile.mkdtemp(prefix="beta-crit-inst-")
        try:
            self.assertEqual(rodar("bash", os.path.join(POL, "instalar.sh"), "--edicao", "escolar", "--destino", destino).returncode, 0)
            raiz = os.path.join(destino, "etc/chromium")
            for dirpath, dirs, files in os.walk(raiz):
                for n in dirs + files:
                    modo = stat.S_IMODE(os.stat(os.path.join(dirpath, n)).st_mode)
                    self.assertEqual(modo & 0o022, 0, f"{os.path.join(dirpath, n)} gravavel por grupo ou outros ({oct(modo)})")
            self.assertTrue(os.path.isfile(os.path.join(destino, "etc/estacao-beta/navegador.origem.json")))
        finally:
            shutil.rmtree(destino, ignore_errors=True)


# --------------------------------------------------------------------------------------- USBGuard
def usbguard_regras(edicao, extras=()):
    """Regras na ordem em que o USBGuard le /etc/usbguard/rules.d/ (por nome do arquivo)."""
    arqs = glob.glob(os.path.join(POL, "desktop/usbguard/camada-comum/*.conf")) + glob.glob(os.path.join(POL, f"desktop/usbguard/edicoes/{edicao}/*.conf"))
    arqs += [os.path.join(REPO, p) for p in extras]
    regras = []
    for p in sorted(arqs, key=os.path.basename):
        regras += [l.strip() for l in ler(p).splitlines() if l.strip() and not l.lstrip().startswith("#")]
    return regras


def casa_interface(padrao, iface):
    return all(a == "*" or a == b for a, b in zip(padrao.split(":"), iface.split(":")))


def casa_conjunto(padroes, ifaces, modo):
    if modo == "equals":
        return len(padroes) == len(ifaces) and any(all(casa_interface(p, i) for p, i in zip(perm, ifaces)) for perm in permutations(padroes))
    cobre = [any(casa_interface(p, i) for i in ifaces) for p in padroes]
    return all(cobre) if modo == "all-of" else any(cobre)


def decisao_usbguard(regras, ifaces, vid_pid="1234:5678", implicita="block"):
    for r in regras:
        m = re.match(r"(allow|block|reject)\s+(?:id\s+(\S+)\s+)?(?:with-interface\s+(equals|all-of|one-of)\s+\{([^}]*)\})?$", r)
        if not m:
            continue
        alvo, vp, modo, lista = m.groups()
        if vp and vp != vid_pid:
            continue
        if modo and not casa_conjunto(lista.split(), ifaces, modo):
            continue
        return alvo
    return implicita


class Travas(Avaliadores):
    # CA5 estacao/travas-shadow-ti (parcial)
    # Parcial: instalar e executar Flatpak de verdade pede o polkit, o fapolicyd e o Flatpak rodando (contêiner).
    # Os dois avaliadores existentes, que interpretam as regras, mostram: a instalacao de Flatpak de sistema e
    # negada a quem nao e da TI (polkit) e nenhum executavel roda de /home, onde fica o Flatpak de usuario
    # (fapolicyd).
    def test_flatpak_de_sistema_negado_e_execucao_a_partir_do_home_negada(self):
        self.exige(avaliador_politicas, r"polkit \[comum\]: org\.freedesktop\.Flatpak\.app-install negado a quem nao e da TI \(resultado: NO\)")
        self.exige(avaliador_politicas, r"polkit \[escolar\]: org\.freedesktop\.Flatpak\.app-install negado a quem nao e da TI \(resultado: NO\)")
        self.exige(avaliador_politicas, r"fapolicyd: execucao a partir de /home/u/\.\.\. e negada \(resultado: deny\)")
        regras = "\n".join(ler(p) for p in sorted(glob.glob(os.path.join(POL, "desktop/fapolicyd/rules.d/*.rules"))))
        self.assertRegex(regras, r"(?m)^deny\w* perm=execute all : dir=/home")

    # CA6 estacao/travas-shadow-ti (parcial)
    # Parcial: montar de verdade e `blockdev --setro` pedem Linux privilegiado (contêiner). O teste usa o
    # simulador de udev do avaliador existente (que roda o auxiliar de verdade) e um avaliador de USBGuard local:
    # armazenamento so leitura sem excecao; escrita so com excecao valida e dentro do prazo; teclado, mouse e
    # token (modulo token-icp) permitidos. Mesa digitalizadora: o teste so confere que a excecao de exemplo tem
    # prazo e que o validador do tenant a exige; a classe HID 03 ja e permitida pela camada comum, entao a
    # mesa nao precisa da excecao para funcionar (observacao, nao reprovacao do CA).
    def test_usb_so_leitura_escrita_so_por_excecao_com_prazo_e_perifericos_permitidos(self):
        self.exige(avaliador_politicas, r"D23 udev: USB sem excecao -> so leitura")
        self.exige(avaliador_politicas, r"D23 udev: USB com excecao valida -> escrita liberada")
        self.exige(avaliador_politicas, r"D23 udev: excecao vencida -> so leitura")
        self.exige(avaliador_politicas, r"D23 udev: excecao sem prazo \(ate\) -> so leitura")
        self.exige(avaliador_politicas, r"D23 udev: no dia seguinte ao prazo a mesma excecao volta a so leitura")
        token = ["estacao/politicas/certificados/token/usbguard/50-token.conf"]
        for ed in ("lite", "comum"):
            r = usbguard_regras(ed, token)
            with self.subTest(ed):
                self.assertEqual(decisao_usbguard(r, ["03:01:01"]), "allow", "teclado")
                self.assertEqual(decisao_usbguard(r, ["03:01:02"]), "allow", "mouse")
                self.assertEqual(decisao_usbguard(r, ["03:01:01", "03:01:02"]), "allow", "teclado e mouse no mesmo receptor")
                self.assertEqual(decisao_usbguard(r, ["0b:00:00"]), "allow", "token/leitor de cartao")
                self.assertEqual(decisao_usbguard(r, ["08:06:50"]), "allow", "armazenamento entra (so leitura vem do udev)")
                self.assertEqual(decisao_usbguard(r, ["08:06:50", "03:01:01"]), "reject", "pendrive que finge ser teclado")
                self.assertEqual(decisao_usbguard(r, ["ff:00:00"]), "block", "dispositivo especifico de fabricante")
        # mesa digitalizadora: a excecao de exemplo tem prazo e o validador do tenant a exige
        ex = ler(os.path.join(POL, "desktop/usbguard/excecao-exemplo.conf.exemplo"))
        self.assertRegex(ex, r"(?m)^# ate: \d{4}-\d{2}-\d{2}$")
        self.assertRegex(ex, r"(?m)^allow id 056a:0374 ")
        self.assertIn("rejeita se faltar \"ate\"", ex)
        yml = ler(os.path.join(REPO, "config/tenants/exemplo-betim/excecoes/usb-mesa-digitalizadora-educacao.yaml"))
        self.assertRegex(yml, r"(?m)^vencimento:")

    # CA7 estacao/travas-shadow-ti (parcial)
    # Parcial: a spec pede `nft` real em contêiner. Aqui o avaliador existente interpreta o `beta.nft` renderizado
    # de cada edicao e perfil, regra a regra, e o teste exige que ele tenha provado: DNS externo (53 e 853, IPv4 e
    # IPv6, TCP e UDP), DoH/DoT/DoQ dos provedores conhecidos, e VPN por porta e protocolo. DoH do Chromium e
    # desligado pela politica. IP literal e 4G ficam documentados como fora do alcance.
    def test_firewall_nega_troca_de_resolvedor_dot_doh_e_vpn_por_porta(self):
        for proto in ("tcp", "udp"):
            for porta in (53, 853):
                for fam in ("IPv4", "IPv6"):
                    self.exige(avaliador_rede, rf"\[comum\] saida: DNS externo {proto}/{porta} \({fam}\) -> drop", 1)
                    self.exige(avaliador_rede, rf"\[escolar\] saida: DNS externo {proto}/{porta} \({fam}\) -> drop", 1)
        for porta in (443, 784, 853, 8853):
            self.exige(avaliador_rede, rf"\[lite\] saida: DoH/DoT/DoQ IPv4 tcp/{porta} -> drop")
            self.exige(avaliador_rede, rf"\[comum\] saida: DoH/DoT/DoQ IPv6 udp/{porta} -> drop")
        for vpn in ("tcp/1194", "udp/1194", "udp/51820", "udp/500", "udp/4500", "tcp/1723", "protocolo esp", "protocolo gre"):
            self.exige(avaliador_rede, rf"\[comum\] saida: VPN {re.escape(vpn)} -> drop")
        self.exige(avaliador_rede, r"saida: DNS do resolvedor do tenant \(IPv4\) -> accept", 7)
        for e in EDICOES:
            self.assertEqual(politicas(renderizar(e))["DnsOverHttpsMode"], "off")
        leia = ler(os.path.join(POL, "rede/ESTUDO.md")).lower()
        self.assertRegex(leia, r"passam pelo firewall.*ip literal.*4g")

    # CA9 estacao/travas-shadow-ti (parcial)
    # Parcial: a segunda frase ("exceção com validade vencida é removida pela reconciliação") pede o agente de
    # reconciliacao numa maquina, que este repositorio ainda nao tem. O teste prova que a CI do tenant reprova
    # excecao sem validade e excecao vencida (validador do tenant), e que a excecao de USB vencida deixa de valer
    # no udev (voltando a so leitura).
    def test_excecao_sem_validade_reprova_a_ci_e_a_vencida_deixa_de_valer(self):
        config_ferr = os.path.join(REPO, "config/ferramentas")
        codigo = (
            "import sys, datetime as dt\n"
            f"sys.path.insert(0, {config_ferr!r}); sys.path.insert(0, {os.path.join(config_ferr, 'tests')!r})\n"
            "import _util, validar\n"
            "res = {}\n"
            "for nome, venc in (('sem', None), ('vencida', dt.date(2026, 1, 14)), ('valida', dt.date(2026, 3, 1))):\n"
            "    t = _util.TenantTemporario()\n"
            "    ex = {'alvo': 'travas.usb', 'escopo': {'secretaria': 'educacao'}, 'justificativa': 'Mesa digitalizadora do laboratorio de arte.', 'dono': 'beta-ti'}\n"
            "    if venc: ex['vencimento'] = venc\n"
            "    t.escrever('excecoes/usb-mesa-digitalizadora-educacao.yaml', ex)\n"
            "    rel, _ = validar.validar_tenant(t.raiz, _util.NUCLEO, hoje=dt.date(2026, 1, 15))\n"
            "    res[nome] = (rel.ok, rel.erros); t.limpar()\n"
            "import json; print(json.dumps(res, default=str))\n")
        r = rodar(os.path.join(REPO, ".venv/bin/python") if os.path.exists(os.path.join(REPO, ".venv/bin/python")) else sys.executable, "-c", codigo)
        if r.returncode != 0 and "yaml" in r.stderr:
            self.skipTest("PyYAML ausente: " + r.stderr.strip()[-120:])
        self.assertEqual(r.returncode, 0, r.stderr)
        res = json.loads(r.stdout.strip().splitlines()[-1])
        self.assertFalse(res["sem"][0])
        self.assertTrue(any("vencimento" in e for e in res["sem"][1]), res["sem"])
        self.assertFalse(res["vencida"][0])
        self.assertTrue(any("excecao vencida em 2026-01-14" in e for e in res["vencida"][1]), res["vencida"])
        self.assertTrue(res["valida"][0], res["valida"])
        self.exige(avaliador_politicas, r"D23 udev: excecao vencida -> so leitura")

    # CA10 estacao/travas-shadow-ti (parcial)
    # Parcial: a spec pede "uma amostra de eventos coletados". Aqui a amostra e a do repositorio (nao sai de
    # uma maquina), e o decoder do Wazuh e as regras sao conferidos pelo avaliador existente: sem URL, e-mail,
    # nome de documento, titulo nem tela.
    def test_amostras_e_decoder_nao_levam_url_conteudo_nem_tela(self):
        self.exige(avaliador_eventos, r"amostras sem URL, e-mail nem nome de documento")
        self.exige(avaliador_eventos, r"decoders nao extraem URL, titulo, tela nem conteudo")

    # CA14 estacao/travas-shadow-ti (parcial)
    # Parcial: `unshare` falhando e o Chromium abrindo so se provam com um kernel real (contêiner com seccomp), e a
    # execucao em /run/user so com o mount real. O teste prova o que os arquivos declaram e os avaliadores
    # interpretam: sysctl que fecha o namespace de usuario nas duas familias, /run/user remontado com noexec e
    # negado pelo fapolicyd, e o timer de DoH que so aceita pacote do tenant com hash conferido.
    def test_userns_run_user_e_atualizacao_da_lista_doh(self):
        self.exige(avaliador_politicas, r"D25 sysctl \[debian\]: kernel\.unprivileged_userns_clone = 0")
        self.exige(avaliador_politicas, r"D25 sysctl \[fedora\]: user\.max_user_namespaces = 0")
        self.exige(avaliador_politicas, r"D25 /run/user: o drop-in de user-runtime-dir@ remonta /run/user/%i com noexec")
        self.exige(avaliador_politicas, r"fapolicyd: execucao a partir de /run/user/1000/\.\.\. e negada")
        self.exige(avaliador_rede, r"DoH: timer com calendario, Persistent e WantedBy=timers\.target")
        self.exige(avaliador_rede, r"DoH: o servico da estacao le o pacote do tenant e nao baixa nada")
        self.exige(avaliador_rede, r"DoH: pacote com hash adulterado falha e mantem o arquivo anterior")


class PoliticasDaEstacao(unittest.TestCase):
    # CA4 estacao/politicas-da-estacao (parcial)
    # Parcial: o GPO vindo do AD (backend `samba-gpupdate`) nao existe neste repositorio. O teste prova as duas
    # metades que existem: uma camada superior que tenta afrouxar a trava de USB nao muda o resultado (o validador
    # do tenant a barra) e o teste de unicidade do avaliador reprova politica duplicada entre arquivos.
    def test_afrouxar_trava_de_usb_e_barrado_e_politica_duplicada_reprova(self):
        config_ferr = os.path.join(REPO, "config/ferramentas")
        py = os.path.join(REPO, ".venv/bin/python")
        codigo = (
            "import sys, datetime as dt\n"
            f"sys.path.insert(0, {config_ferr!r}); sys.path.insert(0, {os.path.join(config_ferr, 'tests')!r})\n"
            "import _util, validar, compor\n"
            "t = _util.TenantTemporario()\n"
            "antes = compor.compor_tenant(t.raiz, _util.NUCLEO).regras\n"
            "t.editar('tenant.yaml', lambda d: d['travas'].update({'usb': 'liberar'}))\n"
            "rel, _ = validar.validar_tenant(t.raiz, _util.NUCLEO, hoje=dt.date(2026, 1, 15))\n"
            "print(rel.ok, ' | '.join(rel.erros)); t.limpar()\n")
        r = rodar(py if os.path.exists(py) else sys.executable, "-c", codigo)
        if r.returncode != 0 and "yaml" in r.stderr:
            self.skipTest("PyYAML ausente")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertTrue(r.stdout.startswith("False "), r.stdout)
        self.assertIn("tentou afrouxar a trava", r.stdout)

        copia = tempfile.mkdtemp(prefix="beta-crit-dup-")
        try:
            alvo = os.path.join(copia, "politicas")
            shutil.copytree(POL, alvo, ignore=shutil.ignore_patterns("__pycache__", "eventos", "rede", "certificados"))
            self.assertEqual(rodar(sys.executable, os.path.join(alvo, "testes/validar_estatico.py"), alvo).returncode, 0, "a copia sem alteracao deveria passar")
            ident = os.path.join(alvo, "chromium/camada-comum/10-identidade.json")
            rede = os.path.join(alvo, "chromium/camada-comum/20-rede-e-privacidade.json")
            chave = next(iter(json.loads(ler(ident))))
            dados = json.loads(ler(rede))
            dados[chave] = json.loads(ler(ident))[chave]  # a mesma politica em dois arquivos
            with open(rede, "w", encoding="utf-8") as f:
                json.dump(dados, f)
            r = rodar(sys.executable, os.path.join(alvo, "testes/validar_estatico.py"), alvo)
            self.assertEqual(r.returncode, 1, r.stdout[-400:])
            self.assertRegex(r.stdout, r"FALHA .*(mais de um arquivo|disjunt|duplicad|repetid)")
        finally:
            shutil.rmtree(copia, ignore_errors=True)

    # CA10 estacao/politicas-da-estacao (parcial)
    # Parcial: "nenhum componente do plano exige assinatura paga de suporte ou licenca paga" tem um lado humano
    # (ler o plano) e o teste so cobre a assinatura paga do Ubuntu: varre o que o repositorio instala e
    # configura (imagens, politicas, instalador, pacotes, renderizadores, nucleo) com o padrao da regra da
    # assinatura paga do Ubuntu em config/proibidos.yaml, a mesma que a avaliacao de proibidos usa. Nao verifica a licenca
    # de cada componente do plano.
    def test_nada_instala_nem_exige_a_assinatura_paga_do_ubuntu(self):
        regras = ler(os.path.join(REPO, "config/proibidos.yaml"))
        bloco = regras.split("- id: " + "ubuntu" + "-pro", 1)[1].split("\n  - id:", 1)[0]
        m = re.search(r"(?m)^\s+padrao:\s*'(.*)'\s*$", bloco)
        self.assertTrue(m, "a regra da assinatura paga do Ubuntu em config/proibidos.yaml mudou de formato")
        padrao = re.compile(m.group(1), re.I)
        self.assertTrue(padrao.search("ubuntu" + " pro"))  # o padrao carregado acha o que deve achar
        achados, lidos = [], 0
        for sub in ("estacao/imagens", "estacao/politicas", "estacao/instalador", "estacao/pacotes", "config/renderizadores", "config/nucleo"):
            for dirpath, dirs, files in os.walk(os.path.join(REPO, sub)):
                dirs[:] = [d for d in dirs if d not in ("saida", "resultados", "__pycache__", "target")]
                for n in files:
                    p = os.path.join(dirpath, n)
                    if os.path.abspath(p) == os.path.abspath(__file__) or os.path.getsize(p) > 400_000 or n.endswith((".png", ".jpg", ".gz", ".zst", ".img", ".pyc")):
                        continue
                    lidos += 1
                    for i, l in enumerate(ler(p).splitlines(), 1):
                        if padrao.search(l):
                            achados.append(f"{os.path.relpath(p, REPO)}:{i}: {l.strip()[:90]}")
        self.assertGreater(lidos, 100)
        self.assertEqual(achados, [])


if __name__ == "__main__":
    unittest.main(verbosity=1)
