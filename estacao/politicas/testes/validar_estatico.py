#!/usr/bin/env python3
"""Validacao estatica das politicas (sem rede, sem Docker, sem privilegio).

Confere: JSON valido; INI/keyfile (dconf, kde, kioskrc); XML do Xfce; sintaxe basica de
regras do fapolicyd, USBGuard e polkit; render.py deterministico e sem politica repetida
entre arquivos, nas tres edicoes; e que instalar.sh grava os modos 0644/0755 (R16).

Uso: validar_estatico.py [RAIZ_DE_POLITICAS]
Saida: linhas OK/FALHA; codigo 1 se houver falha.
"""
import configparser
import filecmp
import glob
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

RAIZ = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
falhas = []


def confere(ok, msg):
    print(("OK    " if ok else "FALHA ") + msg)
    if not ok:
        falhas.append(msg)


def arquivos(padrao):
    return sorted(glob.glob(os.path.join(RAIZ, padrao), recursive=True))


def rel(p):
    return os.path.relpath(p, RAIZ)


# CA3 estacao/navegador-gerenciado (JSON valido em todos os arquivos de politica)
# JSON
for p in arquivos("**/*.json") + arquivos("**/*.json.exemplo"):
    try:
        json.load(open(p, encoding="utf-8")); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None, f"JSON valido: {rel(p)}" + (f" ({erro})" if erro else ""))

# INI / keyfile
for p in [os.path.join(RAIZ, "desktop/dconf/db/beta.d/00-travas")] + arquivos("desktop/kde/*") + [os.path.join(RAIZ, "desktop/xfce/kioskrc")]:
    cp = configparser.ConfigParser(interpolation=None, strict=True, delimiters=("=",))
    cp.optionxform = str
    try:
        cp.read(p, encoding="utf-8"); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None and (cp.sections() or "locks" in p), f"INI valido: {rel(p)}" + (f" ({erro})" if erro else ""))

# travas do dconf: toda chave travada existe nos valores
valores = open(os.path.join(RAIZ, "desktop/dconf/db/beta.d/00-travas")).read()
chaves = set()
sec = None
for l in valores.splitlines():
    m = re.match(r"\[(.+)\]", l)
    if m:
        sec = m.group(1)
    elif "=" in l and not l.startswith("#"):
        chaves.add(f"/{sec}/{l.split('=')[0].strip()}")
travas = [l.strip() for l in open(os.path.join(RAIZ, "desktop/dconf/db/beta.d/locks/00-travas")) if l.strip() and not l.startswith("#")]
confere(travas and all(t in chaves for t in travas), "dconf: toda chave em locks/ tem valor definido em 00-travas")

# XML
for p in arquivos("desktop/xfce/xfconf/*.xml"):
    try:
        ET.parse(p); erro = None
    except Exception as e:  # noqa: BLE001
        erro = e
    confere(erro is None, f"XML valido: {rel(p)}")

# fapolicyd: cada linha util e decisao ou macro
for p in arquivos("desktop/fapolicyd/rules.d/*.rules"):
    ruins = [l for l in open(p) if l.strip() and not l.lstrip().startswith(("#", "%", "allow", "deny", "allow_audit", "deny_audit", "allow_syslog", "deny_syslog", "allow_log", "deny_log"))]
    confere(not ruins, f"fapolicyd: sintaxe basica de {rel(p)}")

# USBGuard
for p in arquivos("desktop/usbguard/*/*.conf") + arquivos("desktop/usbguard/*/*/*.conf"):
    ruins = [l for l in open(p) if l.strip() and not l.lstrip().startswith(("#", "allow ", "block ", "reject "))]
    confere(not ruins, f"USBGuard: sintaxe basica de {rel(p)}")

# polkit: JavaScript valido (so se houver node)
node = shutil.which("node")
for p in arquivos("desktop/polkit/**/*.rules"):
    if node:
        js = os.path.join(tempfile.mkdtemp(), "regra.js")  # node so confere arquivo .js
        shutil.copy(p, js)
        r = subprocess.run([node, "--check", js], capture_output=True, text=True)
        shutil.rmtree(os.path.dirname(js), ignore_errors=True)
        confere(r.returncode == 0, f"polkit: JavaScript valido: {rel(p)}")
    else:
        print(f"PULOU polkit: sem node, {rel(p)} nao conferido")

# scripts
for p in [os.path.join(RAIZ, "instalar.sh"), os.path.join(RAIZ, "testes/test_sistema.sh"), os.path.join(RAIZ, "chromium/empacotar-tema.sh")]:
    r = subprocess.run(["bash", "-n", p], capture_output=True, text=True)
    confere(r.returncode == 0, f"bash -n {rel(p)}")

# render.py: determinismo e unicidade, por edicao
render = os.path.join(RAIZ, "chromium/render.py")
env = os.path.join(RAIZ, "chromium/exemplo.env")
tmp = tempfile.mkdtemp()
try:
    for ed in ("lite", "comum", "escolar"):
        saidas = []
        for n in (1, 2):
            s = os.path.join(tmp, f"{ed}{n}")
            r = subprocess.run([sys.executable, render, "--edicao", ed, "--vars", env, "--saida", s], capture_output=True, text=True)
            confere(r.returncode == 0, f"render.py [{ed}] execucao {n}" + ("" if r.returncode == 0 else f": {r.stderr.strip()[:200]}"))
            saidas.append(s)
        if not all(os.path.isdir(s) for s in saidas):
            continue
        # CA3 estacao/navegador-gerenciado (mesmos bytes; sem politica repetida entre arquivos)
        cmp = filecmp.dircmp(*saidas)
        iguais = not (cmp.left_only or cmp.right_only or cmp.diff_files)
        for sub in cmp.subdirs.values():
            iguais = iguais and not (sub.left_only or sub.right_only or sub.diff_files)
        confere(iguais, f"render.py [{ed}] mesma entrada, mesmos bytes (CA3)")
        vistas = {}
        for p in sorted(glob.glob(os.path.join(saidas[0], "managed", "*.json"))):
            for k in json.load(open(p)):
                vistas.setdefault(k, []).append(os.path.basename(p))
        dup = {k: v for k, v in vistas.items() if len(v) > 1}
        confere(not dup, f"render.py [{ed}] nenhuma politica em mais de um arquivo (R4)" + (f": {dup}" if dup else ""))
        origem = json.load(open(os.path.join(saidas[0], "navegador.origem.json")))["politicas"]
        confere(set(origem) == set(vistas), f"render.py [{ed}] navegador.origem.json lista todas as chaves (R15)")
        dns = [json.load(open(p)).get("DnsOverHttpsMode") for p in glob.glob(os.path.join(saidas[0], "managed", "*.json"))]
        confere([v for v in dns if v is not None] == ["off"], f"render.py [{ed}] DnsOverHttpsMode = off (R9)")
        # Invariantes de seguranca do navegador, por edicao renderizada (extensoes e DevTools)
        efetivas = {}
        for p in glob.glob(os.path.join(saidas[0], "managed", "*.json")):
            efetivas.update(json.load(open(p)))
        confere("*" in (efetivas.get("ExtensionInstallBlocklist") or []), f"render.py [{ed}] ExtensionInstallBlocklist bloqueia tudo (\"*\")")
        confere(efetivas.get("DeveloperToolsAvailability") == 2, f"render.py [{ed}] DeveloperToolsAvailability = 2 (DevTools bloqueado)")

    # instalar.sh numa raiz temporaria: modos (R16)
    for ed in ("lite", "comum", "escolar"):
        d = os.path.join(tmp, "raiz-" + ed)
        r = subprocess.run(["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", ed, "--destino", d], capture_output=True, text=True)
        if r.returncode != 0:
            confere(False, f"instalar.sh [{ed}]: {(r.stderr or r.stdout).strip()[:200]}")
            continue
        confere(True, f"instalar.sh [{ed}] instala em raiz temporaria")
        ruins = []
        for p in glob.glob(os.path.join(d, "etc/chromium/**/*"), recursive=True) + [os.path.join(d, "etc/estacao-beta/navegador.origem.json")]:
            m = stat.S_IMODE(os.stat(p).st_mode)
            if os.path.isfile(p) and m != 0o644:
                ruins.append((os.path.relpath(p, d), oct(m)))
        confere(not ruins, f"instalar.sh [{ed}] arquivos de politica do navegador em 0644 (R16)" + (f": {ruins}" if ruins else ""))
        confere(os.path.isfile(os.path.join(d, "etc/usbguard/rules.d/00-rejeita-compostos.conf")), f"instalar.sh [{ed}] instala regras do USBGuard")
        escolar = os.path.isfile(os.path.join(d, "etc/polkit-1/rules.d/50-beta-escolar.rules"))
        confere(escolar == (ed == "escolar"), f"instalar.sh [{ed}] regra polkit da Escolar so na Escolar")
finally:
    shutil.rmtree(tmp, ignore_errors=True)


# ---------------------------------------------------------------------------------------------
# Invariantes de seguranca (valem para qualquer formato do arquivo; nao comparam texto literal).
# ---------------------------------------------------------------------------------------------

def util(texto, comentario="#"):
    """Linhas sem comentario nem vazias."""
    return [l.strip() for l in texto.splitlines() if l.strip() and not l.lstrip().startswith(comentario)]


# Chromium: toda politica da camada comum, lida do codigo-fonte (antes da composicao por edicao)
comum = {}
for p in arquivos("chromium/camada-comum/*.json"):
    try:
        comum.update(json.load(open(p, encoding="utf-8")))
    except ValueError:
        pass
confere("*" in (comum.get("ExtensionInstallBlocklist") or []), "camada comum: ExtensionInstallBlocklist contem \"*\"")
confere(comum.get("DeveloperToolsAvailability") == 2, "camada comum: DeveloperToolsAvailability = 2")

# fapolicyd: avalia as regras em ordem (arquivos em ordem alfabetica, como o daemon) para um
# executavel qualquer em cada area gravavel. Condicao desconhecida = "talvez" (conservador).
def regras_fapolicyd():
    saida = []
    for p in arquivos("desktop/fapolicyd/rules.d/*.rules"):
        for l in util(open(p).read()):
            if l.startswith("%"):
                continue
            m = re.match(r"(allow|deny)\w*\s+perm=(\w+)\s+(.*?)\s*:\s*(.*)$", l)
            if m:
                saida.append((m.group(1), m.group(2), m.group(3).strip(), m.group(4).strip(), l))
    return saida


def casa_fapolicyd(regra, perm, area):
    """True, False ou None (talvez) para execucao de `perm` por qualquer programa em `area`."""
    _, p, sujeito, objeto, _ = regra
    if p not in (perm, "any"):
        return False
    resultado = True
    if sujeito != "all":
        resultado = None
    for tok in objeto.split():
        if tok == "all":
            continue
        m = re.match(r"dir=(\S+)$", tok)
        if m:
            if not area.startswith(m.group(1)):
                return False
            continue
        resultado = None  # ftype, trust, exe...: nao da para garantir que casa
    return resultado


def decisao_fapolicyd(regras, perm, area):
    for r in regras:
        c = casa_fapolicyd(r, perm, area)
        if c is False:
            continue
        if c is True:
            return r[0]
        if r[0] == "allow":
            return "allow?"
    return "allow"  # sem regra: o fapolicyd permite


rf = regras_fapolicyd()
confere(bool(rf), "fapolicyd: ha regras")
for area in ("/home/u/x", "/tmp/x", "/var/tmp/x", "/dev/shm/x", "/run/user/1000/x"):
    d = decisao_fapolicyd(rf, "execute", area)
    confere(d == "deny", f"fapolicyd: execucao a partir de {area.rsplit('/', 1)[0]}/... e negada (resultado: {d})")
exec_regras = [r for r in rf if r[1] in ("execute", "any")]
ultima = exec_regras[-1] if exec_regras else None
confere(bool(ultima) and ultima[0] == "deny" and ultima[2] == "all" and ultima[3] == "all", "fapolicyd: a ultima regra que trata execucao e deny para tudo")

# polkit: executa as regras com um polkit simulado (precisa de node) e confere o resultado
POLKIT_DIR = os.path.join(RAIZ, "desktop/polkit")
ACOES_TI = [
    "org.freedesktop.packagekit.package-install", "org.freedesktop.packagekit.system-update",
    "org.freedesktop.Flatpak.app-install", "org.freedesktop.policykit.exec",
    "org.freedesktop.systemd1.manage-unit-files", "org.freedesktop.NetworkManager.settings.modify.system",
    "org.estacaobeta.rede.configurar", "org.estacaobeta.certificado.instalar-ac",
    "org.freedesktop.udisks2.filesystem-mount-system", "org.freedesktop.udisks2.filesystem-fstab", "org.freedesktop.udisks2.modify-device",
]
ACOES_ESCOLAR = ["org.freedesktop.udisks2.filesystem-mount", "org.freedesktop.login1.power-off", "org.freedesktop.NetworkManager.settings.modify.own"]
if node:
    harness = os.path.join(RAIZ, "testes/avalia_polkit.js")
    for ed, arqs, acoes in (("comum", ["camada-comum/49-beta-travas.rules"], ACOES_TI),
                            ("escolar", ["camada-comum/49-beta-travas.rules", "edicoes/escolar/50-beta-escolar.rules"], ACOES_TI + ACOES_ESCOLAR)):
        arqs = [os.path.join(POLKIT_DIR, a) for a in arqs]
        r = subprocess.run([node, harness] + arqs, input=json.dumps(acoes + ["org.exemplo.qualquer"]), capture_output=True, text=True)
        try:
            res = json.loads(r.stdout)
        except ValueError:
            confere(False, f"polkit [{ed}]: avaliacao falhou: {(r.stderr or r.stdout).strip()[:200]}")
            continue
        for a in acoes:
            confere(res[a]["aluno"] == "NO", f"polkit [{ed}]: {a} negado a quem nao e da TI (resultado: {res[a]['aluno']})")
            if a in ACOES_ESCOLAR:
                confere(res[a]["ti"] == "NOT_HANDLED", f"polkit [{ed}]: {a} nao e restrito a TI pela camada Escolar")
                continue
            confere(res[a]["ti"] in ("AUTH_SELF_KEEP", "AUTH_SELF", "AUTH_ADMIN", "AUTH_ADMIN_KEEP"), f"polkit [{ed}]: {a} exige autenticacao da TI (resultado: {res[a]['ti']})")
        confere(res["org.exemplo.qualquer"]["aluno"] == "NOT_HANDLED", f"polkit [{ed}]: acao fora da lista nao e tratada")
        if ed != "escolar":
            # D23: o pendrive removivel monta (so leitura, pela regra udev); a Beta nao nega o mount comum
            r2 = subprocess.run([node, harness] + arqs, input=json.dumps(["org.freedesktop.udisks2.filesystem-mount"]), capture_output=True, text=True)
            confere(json.loads(r2.stdout)["org.freedesktop.udisks2.filesystem-mount"]["aluno"] == "NOT_HANDLED", f"polkit [{ed}]: montar pendrive removivel segue o padrao do udisks (so leitura vem do udev)")
else:
    print("PULOU polkit: sem node, comportamento das regras nao conferido")
# Sem node, e sempre: nenhuma regra devolve YES nem trata todos como TI
for p in arquivos("desktop/polkit/**/*.rules"):
    t = re.sub(r"//.*", "", open(p).read())
    confere("Result.YES" not in t and not re.search(r"if\s*\(\s*(true|1)\s*\)", t), f"polkit: {rel(p)} nao concede YES nem trata todos como TI")

# Montagem: toda montagem de /tmp, /home (e /var/home), /var/tmp e /dev/shm tem noexec
def ponto_da_unidade(nome):
    base = re.sub(r"\.mount(\.d)?$", "", nome)
    return "/" + base.replace("-", "/") if base != "-" else "/"


montagens = {}
for p in arquivos("desktop/montagem/systemd/*.mount") + arquivos("desktop/montagem/systemd/*.mount.d/*.conf"):
    unidade = os.path.basename(p) if p.endswith(".mount") else os.path.basename(os.path.dirname(p))
    onde = ponto_da_unidade(unidade)
    for l in util(open(p).read()):
        m = re.match(r"Options\s*=\s*(.*)", l)
        if m:
            montagens.setdefault(onde, []).append(set(m.group(1).split(",")))
for ponto in ("/tmp", "/dev/shm", "/var/tmp"):
    confere(ponto in montagens, f"montagem: ha unidade para {ponto}")
confere("/home" in montagens or "/var/home" in montagens, "montagem: ha unidade para /home (ou /var/home)")
for ponto, listas in sorted(montagens.items()):
    confere(all("noexec" in o for o in listas), f"montagem: {ponto} tem noexec em todas as unidades")
for p in arquivos("desktop/montagem/fstab.exemplo"):
    for l in open(p):
        campos = l.lstrip("# ").split()
        if len(campos) >= 4 and campos[1] in ("/home", "/tmp", "/var/tmp", "/dev/shm"):
            confere("noexec" in campos[3].split(","), f"montagem: fstab de exemplo para {campos[1]} tem noexec")

# USBGuard: bloqueio por padrao e rejeicao de dispositivo composto antes de qualquer allow
ug = open(os.path.join(RAIZ, "desktop/usbguard/usbguard-daemon.conf")).read()
confere(re.search(r"^ImplicitPolicyTarget\s*=\s*block\s*$", ug, re.M) is not None, "USBGuard: ImplicitPolicyTarget=block")
for ed in ("lite", "comum", "escolar"):
    arqs = arquivos("desktop/usbguard/camada-comum/*.conf") + arquivos(f"desktop/usbguard/edicoes/{ed}/*.conf")
    arqs.sort(key=os.path.basename)  # /etc/usbguard/rules.d/ e lido em ordem de nome
    linhas = [l for p in arqs for l in util(open(p).read())]
    primeiro_allow = next((i for i, l in enumerate(linhas) if l.startswith("allow")), len(linhas))
    rejeitadas = linhas[:primeiro_allow]
    for cls, nome in (("03", "teclado/HID"), ("02", "rede"), ("0a", "dados CDC"), ("ff", "especifico do fabricante")):
        ok_ = any(l.startswith("reject") and "08:*:*" in l and f"{cls}:*:*" in l for l in rejeitadas)
        confere(ok_, f"USBGuard [{ed}]: armazenamento + {nome} e rejeitado antes de qualquer allow")
    confere(any(l.startswith("reject") and "02:06" in l for l in rejeitadas), f"USBGuard [{ed}]: dispositivo de rede USB e rejeitado antes de qualquer allow")

# dconf: bloqueio de tela ligado e toda chave do screensaver travada
sec = None
valores_dconf = {}
for l in open(os.path.join(RAIZ, "desktop/dconf/db/beta.d/00-travas")):
    l = l.strip()
    m = re.match(r"\[(.+)\]$", l)
    if m:
        sec = m.group(1)
    elif "=" in l and not l.startswith("#"):
        k, v = l.split("=", 1)
        valores_dconf[f"/{sec}/{k.strip()}"] = v.strip()
confere(valores_dconf.get("/org/gnome/desktop/screensaver/lock-enabled") == "true", "dconf: lock-enabled = true")
travados = set(travas)
faltam = [k for k in valores_dconf if k.startswith("/org/gnome/desktop/screensaver/") and k not in travados]
confere(not faltam, "dconf: toda chave do screensaver esta travada" + (f" (faltam {faltam})" if faltam else ""))

# sudoers: so o grupo da TI, sempre com senha
for p in arquivos("desktop/sudoers.d/*"):
    ls = [l for l in util(open(p).read()) if not l.startswith("Defaults")]
    confere(bool(ls), f"sudoers: {rel(p)} tem regra de usuario")
    confere(all(re.match(r"%beta-ti\s", l) for l in ls), f"sudoers: {rel(p)} so concede ao grupo %beta-ti")
    texto = "\n".join(util(open(p).read()))
    confere(not re.search(r"NOPASSWD|!authenticate", texto), f"sudoers: {rel(p)} sempre pede senha")

# ---------------------------------------------------------------------------------------------
# D23: armazenamento USB so leitura por padrao. Exige regra do USBGuard, regra udev e excecao com prazo.
# ---------------------------------------------------------------------------------------------
ug_ed = {}
for ed in ("lite", "comum", "escolar"):
    arqs = arquivos("desktop/usbguard/camada-comum/*.conf") + arquivos(f"desktop/usbguard/edicoes/{ed}/*.conf")
    arqs.sort(key=os.path.basename)
    ug_ed[ed] = [l for p in arqs for l in util(open(p).read())]
for ed in ("lite", "comum"):
    alw08 = [l for l in ug_ed[ed] if l.startswith("allow") and "08:" in l]
    confere(alw08 == ["allow with-interface equals { 08:*:* }"], f"D23 USBGuard [{ed}]: armazenamento so entra como classe 08 pura (composto ja rejeitado)")
    i08 = next((i for i, l in enumerate(ug_ed[ed]) if l in alw08), -1)
    confere(i08 > max(i for i, l in enumerate(ug_ed[ed]) if l.startswith("reject")), f"D23 USBGuard [{ed}]: o allow de armazenamento vem depois de todo reject")
confere(not any("08:" in l and l.startswith("allow") for l in ug_ed["escolar"]), "D23 USBGuard [escolar]: segue sem armazenamento (aluno nao monta disco)")

# Simulador minimo do udev: avalia a regra, em ordem, para um disco USB. IMPORT{program} roda de verdade
# o auxiliar com BETA_USB_DIR e BETA_HOJE de prova.
UDEV = os.path.join(RAIZ, "desktop/armazenamento/udev/70-beta-usb-somente-leitura.rules")
HELPER = os.path.join(RAIZ, "desktop/armazenamento/libexec/usb-escrita-permitida")


def udev_casa(padrao, valor):
    import fnmatch
    return any(fnmatch.fnmatchcase(valor, alt) for alt in padrao.split("|"))


def simula_udev(disp, dirx, hoje):
    """disp: dict com subsystems, idVendor, idProduct, serial. Devolve (env, run)."""
    env = {"DEVTYPE": "disk"}
    run = []
    linhas = [l.strip() for l in open(UDEV) if l.strip() and not l.strip().startswith("#")]
    pulando = None
    for l in linhas:
        if l.startswith("LABEL="):
            if pulando == l.split("=", 1)[1].strip('"'):
                pulando = None
            continue
        if pulando:
            continue
        casou, goto, atrib = True, None, []
        for m in re.finditer(r'(\w+)(?:\{([^}]*)\})?\s*(==|!=|\+=|=)\s*"([^"]*)"', l):
            chave, sub, op, val = m.groups()
            if op in ("==", "!="):
                atual = {"ACTION": "add", "SUBSYSTEM": "block", "SUBSYSTEMS": disp["subsystems"]}.get(chave)
                if chave == "ENV":
                    atual = env.get(sub, "")
                if chave == "ATTRS":
                    atual = disp.get(sub, "")
                ok_ = udev_casa(val, atual if atual is not None else "")
                if ok_ != (op == "=="):
                    casou = False
                    break
            else:
                atrib.append((chave, sub, op, val))
        if not casou:
            continue
        for chave, sub, op, val in atrib:
            if chave == "ENV":
                env[sub] = val
            elif chave == "GOTO":
                goto = val
            elif chave == "RUN":
                run.append(val)
            elif chave == "IMPORT":
                cmd = val.replace("$attr{idVendor}", disp["idVendor"]).replace("$attr{idProduct}", disp["idProduct"]).replace("$attr{serial}", disp.get("serial", ""))
                cmd = cmd.replace("/usr/libexec/beta/usb-escrita-permitida", HELPER).split()
                e = dict(os.environ, BETA_USB_DIR=dirx, BETA_HOJE=hoje)
                for linha in subprocess.run(["sh"] + cmd, capture_output=True, text=True, env=e).stdout.splitlines():
                    k, _, v = linha.partition("=")
                    env[k] = v
        if goto:
            pulando = goto
    return env, run


tdir = tempfile.mkdtemp()
try:
    def excecao(nome, **campos):
        with open(os.path.join(tdir, nome + ".conf"), "w") as f:
            for k, v in campos.items():
                f.write(f"{k}={v}\n")
    excecao("valida", id="a", vendor="0951", product="1666", ate="2026-12-31")
    excecao("vencida", id="b", vendor="0bda", product="0316", ate="2026-06-30")
    excecao("sem-prazo", id="c", vendor="aaaa", product="0001")
    excecao("serial", id="d", vendor="bbbb", product="0002", serial="ABC", ate="2026-12-31")
    excecao("maiuscula", id="e", vendor="CCCC", product="0003", ate="2026-12-31")
    # marcador único por execução: um /tmp/x deixado por outro processo não pode reprovar nem mascarar o teste
    marca_injecao = os.path.join(tdir, "injecao-executou")
    excecao("injecao", id="f", vendor="dddd", product="0004; touch " + marca_injecao, ate="2026-12-31")
    base_usb = {"subsystems": "usb"}
    casos = [
        ("USB sem excecao", dict(base_usb, idVendor="1234", idProduct="5678"), False),
        ("USB com excecao valida", dict(base_usb, idVendor="0951", idProduct="1666"), True),
        ("excecao valida no ultimo dia (ate inclusivo)", dict(base_usb, idVendor="0951", idProduct="1666"), True),
        ("excecao vencida", dict(base_usb, idVendor="0bda", idProduct="0316"), False),
        ("excecao sem prazo (ate)", dict(base_usb, idVendor="aaaa", idProduct="0001"), False),
        ("excecao com serial, serial errado", dict(base_usb, idVendor="bbbb", idProduct="0002", serial="XYZ"), False),
        ("excecao com serial, serial certo", dict(base_usb, idVendor="bbbb", idProduct="0002", serial="ABC"), True),
        ("vendor em maiuscula no arquivo", dict(base_usb, idVendor="cccc", idProduct="0003"), True),
        ("campo malformado no arquivo", dict(base_usb, idVendor="dddd", idProduct="0004"), False),
    ]
    for nome, disp, esperado_rw in casos:
        hoje = "2026-12-31"
        env, run = simula_udev(disp, tdir, hoje)
        opcoes = env.get("UDISKS_MOUNT_OPTIONS_DEFAULTS", "").split(",")
        seguras = {"nodev", "nosuid", "noexec"} <= set(opcoes)
        if esperado_rw:
            ok_ = "rw" in opcoes and seguras and any("--setrw" in r for r in run) and not any("--setro" in r for r in run)
        else:
            ok_ = "ro" in opcoes and "rw" not in opcoes and seguras and any("--setro" in r for r in run) and not any("--setrw" in r for r in run)
        confere(ok_, f"D23 udev: {nome} -> {'escrita liberada' if esperado_rw else 'so leitura (ro + blockdev --setro)'}; sempre nodev,nosuid,noexec")
    env, run = simula_udev(dict(base_usb, idVendor="0951", idProduct="1666"), tdir, "2027-01-01")
    confere("ro" in env.get("UDISKS_MOUNT_OPTIONS_DEFAULTS", "").split(",") and any("--setro" in r for r in run), "D23 udev: no dia seguinte ao prazo a mesma excecao volta a so leitura")
    env, run = simula_udev(dict(subsystems="pci", idVendor="0951", idProduct="1666"), tdir, "2026-12-31")
    confere(not run and "UDISKS_MOUNT_OPTIONS_DEFAULTS" not in env, "D23 udev: disco que nao e USB nao e tocado")
    confere(not os.path.exists(marca_injecao), "D23 auxiliar: valor malformado no arquivo de excecao nao vira comando")
finally:
    shutil.rmtree(tdir, ignore_errors=True)
confere(os.access(HELPER, os.X_OK), "D23 auxiliar usb-escrita-permitida e executavel")
timer_ug = open(os.path.join(RAIZ, "desktop/armazenamento/systemd/beta-usb-escrita-expirar.timer")).read()
confere("OnUnitActiveSec=" in timer_ug and "WantedBy=timers.target" in timer_ug, "D23 timer de vencimento da excecao reavalia periodicamente")
confere("udevadm trigger" in open(os.path.join(RAIZ, "desktop/armazenamento/systemd/beta-usb-escrita-expirar.service")).read(), "D23 servico de vencimento reaciona o udev")

# ---------------------------------------------------------------------------------------------
# D25: sem namespace de usuario para o comum, /run/user sem execucao, timer de DoH (rede/).
# ---------------------------------------------------------------------------------------------
def sysctls(p):
    return {k.strip(): v.strip() for k, _, v in (l.partition("=") for l in util(open(p).read()))}

confere(sysctls(os.path.join(RAIZ, "desktop/sysctl/50-beta-userns.debian.conf")) == {"kernel.unprivileged_userns_clone": "0"}, "D25 sysctl [debian]: kernel.unprivileged_userns_clone = 0")
confere(sysctls(os.path.join(RAIZ, "desktop/sysctl/50-beta-userns.fedora.conf")) == {"user.max_user_namespaces": "0"}, "D25 sysctl [fedora]: user.max_user_namespaces = 0")
ru = open(os.path.join(RAIZ, "desktop/run-user/10-beta-noexec.conf")).read()
m_ru = re.search(r"^ExecStartPost=(\S+)\s+(.*)$", ru, re.M)
confere(bool(m_ru) and "remount" in m_ru.group(2) and "noexec" in re.search(r"-o\s+(\S+)", m_ru.group(2)).group(1).split(",") and m_ru.group(2).split()[-1] == "/run/user/%i",
        "D25 /run/user: o drop-in de user-runtime-dir@ remonta /run/user/%i com noexec")
confere(re.search(r"^\[Service\]", ru, re.M) is not None, "D25 /run/user: drop-in com secao [Service]")
fap = "\n".join(util(open(os.path.join(RAIZ, "desktop/fapolicyd/rules.d/05-beta-areas-gravaveis.rules")).read()))
confere(re.search(r"^deny\w* perm=execute all : dir=/run/user/", fap, re.M) is not None, "D25 /run/user: o fapolicyd tambem nega execucao (camada dupla)")
tmp2 = tempfile.mkdtemp()
try:
    for base, os_id, esperado in (("debian", "debian", "kernel.unprivileged_userns_clone"), ("fedora", "fedora", "user.max_user_namespaces"), ("auto-fedora", "fedora", "user.max_user_namespaces"),
                                  ("auto-rhel", 'rhel\nID_LIKE="rhel centos fedora"', "user.max_user_namespaces"), ("auto-debian", "debian", "kernel.unprivileged_userns_clone")):
        d = os.path.join(tmp2, base); os.makedirs(os.path.join(d, "etc"))
        open(os.path.join(d, "etc/os-release"), "w").write(f"ID={os_id}\n")
        cmd = ["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", "comum", "--sem-chromium", "--destino", d]
        if not base.startswith("auto"):
            cmd += ["--base", base]
        r = subprocess.run(cmd, capture_output=True, text=True)
        alvo = os.path.join(d, "etc/sysctl.d/50-beta-userns.conf")
        confere(r.returncode == 0 and os.path.isfile(alvo) and list(sysctls(alvo)) == [esperado], f"instalar.sh [{base}] instala o sysctl de userns da base ({esperado})")
        if base == "debian":
            for rel_, modo in (("usr/libexec/beta/usb-escrita-permitida", 0o755), ("etc/udev/rules.d/70-beta-usb-somente-leitura.rules", 0o644),
                               ("etc/systemd/system/user-runtime-dir@.service.d/10-beta-noexec.conf", 0o644), ("etc/systemd/system/beta-usb-escrita-expirar.timer", 0o644)):
                f = os.path.join(d, rel_)
                confere(os.path.isfile(f) and stat.S_IMODE(os.stat(f).st_mode) == modo, f"instalar.sh instala {rel_} ({oct(modo)})")
            confere(os.path.isdir(os.path.join(d, "etc/beta/usb-escrita.d")), "instalar.sh cria /etc/beta/usb-escrita.d para as excecoes do tenant")
    # Invariante (ADR estacao/workstation-excecoes-as-travas): --userns permitir so vale na Workstation com o perfil desenvolvimento.
    def inst_userns(nome, edicao, perfil, userns="permitir"):
        d = os.path.join(tmp2, nome); os.makedirs(os.path.join(d, "etc"))
        cmd = ["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", edicao, "--sem-chromium", "--destino", d, "--userns", userns]
        if perfil:
            cmd += ["--perfil", perfil]
        return subprocess.run(cmd, capture_output=True, text=True), d
    for edicao, perfil in (("comum", None), ("comum", "desenvolvimento"), ("lite", None), ("lite", "desenvolvimento"),
                           ("escolar", "escola"), ("escolar", "desenvolvimento"), ("workstation", "engenharia-cad")):
        r, d = inst_userns(f"recusa-{edicao}-{perfil}", edicao, perfil)
        confere(r.returncode == 2 and "--userns permitir so vale" in r.stderr and not os.path.exists(os.path.join(d, "etc/sysctl.d")),
                f"instalar.sh recusa --userns permitir com edicao={edicao} perfil={perfil or 'nenhum'} (codigo {r.returncode}), sem gravar nada")
    r, d = inst_userns("ws-dev", "workstation", "desenvolvimento")
    alvo = os.path.join(d, "etc/sysctl.d/50-beta-userns.conf")
    confere(r.returncode == 0 and os.path.isfile(alvo) and os.path.isfile(os.path.join(d, "etc/audit/rules.d/50-beta-userns.rules")),
            "instalar.sh aceita --userns permitir na Workstation com perfil desenvolvimento (sysctl de desenvolvimento e auditoria)")
    r, d = inst_userns("comum-bloquear", "comum", None, "bloquear")
    confere(r.returncode == 0, "instalar.sh aceita --userns bloquear na Comum")
    r, d = inst_userns("talvez", "comum", None, "talvez")
    confere(r.returncode == 2 and "bloquear|permitir" in r.stderr, "instalar.sh rejeita --userns invalido")
finally:
    shutil.rmtree(tmp2, ignore_errors=True)

print(f"\nResumo estatico: {len(falhas)} falha(s)")
sys.exit(1 if falhas else 0)
