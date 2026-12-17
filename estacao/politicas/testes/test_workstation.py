#!/usr/bin/env python3
"""Invariantes estaticos das excecoes da edicao Workstation (spec estacao/edicao-workstation).

Sem Docker, sem rede, sem privilegio. Cada bloco confere uma invariante, nao um texto literal:
  I1  userns so liberado com perfil=desenvolvimento (e a auditoria e a area de execucao vao junto)
  I2  fapolicyd: o que a Comum nega continua negado; o unico acrescimo e /srv/dev, auditado
  I3  /srv/dev nao herda do /home: montagem com nosuid e nodev, regra do fapolicyd na mesma pasta
  I4  USB: escrita so por excecao com prazo, com teto por perfil; USBGuard sem armazenamento composto
  I5  navegador gerenciado identico ao da Comum
Uso: test_workstation.py [RAIZ_DE_POLITICAS]
"""
import datetime
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

RAIZ = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
W = os.path.join(RAIZ, "desktop/workstation")
falhas = []
PERFIS_WS = ["engenharia-cad", "geoprocessamento", "audiovisual", "desenvolvimento"]
OUTROS = ["administrativo", "ti-suporte"]  # a trava e por perfil, nao pela lista da edicao


def confere(ok, msg):
    print(("OK    " if ok else "FALHA ") + msg)
    if not ok:
        falhas.append(msg)


def util(texto):
    return [l.strip() for l in texto.splitlines() if l.strip() and not l.strip().startswith("#")]


def instalar(destino, perfil, base="debian", extra=()):
    cmd = ["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", "workstation", "--perfil", perfil,
           "--sem-chromium", "--base", base, "--destino", destino, *extra]
    return subprocess.run(cmd, capture_output=True, text=True)


def valor_sysctl(destino):
    p = os.path.join(destino, "etc/sysctl.d/50-beta-userns.conf")
    if not os.path.isfile(p):
        return None
    return {k.strip(): v.strip() for k, _, v in (l.partition("=") for l in util(open(p).read()))}


tmp = tempfile.mkdtemp(prefix="beta-workstation-teste-")
try:
    # ------------------------------------------------------------------ I1
    for base, chave, fechado in (("debian", "kernel.unprivileged_userns_clone", "0"), ("fedora", "user.max_user_namespaces", "0")):
        for perfil in PERFIS_WS + OUTROS:
            d = os.path.join(tmp, f"{base}-{perfil}")
            r = instalar(d, perfil, base)
            if r.returncode != 0:
                confere(False, f"instalar.sh workstation/{perfil}/{base}: {(r.stderr or r.stdout).strip()[:160]}")
                continue
            sc = valor_sysctl(d)
            dev = perfil == "desenvolvimento"
            aberto = sc is not None and chave in sc and sc[chave] != "0"
            confere(aberto == dev, f"I1 [{base}] userns {'liberado' if dev else 'fechado'} para o perfil {perfil} ({sc})")
            audit = os.path.isfile(os.path.join(d, "etc/audit/rules.d/50-beta-userns.rules"))
            confere(audit == dev, f"I1 [{base}] auditoria beta-userns instalada so com desenvolvimento ({perfil})")
            confere(os.path.isfile(os.path.join(d, "etc/systemd/system/srv-dev.mount")) == dev, f"I1 [{base}] /srv/dev montado so com desenvolvimento ({perfil})")
            confere(os.path.isfile(os.path.join(d, "etc/fapolicyd/rules.d/30-beta-workstation-dev.rules")) == dev, f"I1 [{base}] regra de execucao em /srv/dev so com desenvolvimento ({perfil})")
            confere(os.path.isfile(os.path.join(d, "etc/profile.d/beta-dev.sh")) == dev, f"I1 [{base}] profile.d de desenvolvimento so com desenvolvimento ({perfil})")
            if base == "debian":
                r2 = instalar(os.path.join(tmp, f"forcado-{perfil}"), perfil, base, ("--userns", "permitir"))
                confere((r2.returncode == 0) == dev, f"I1 --userns permitir {'aceito' if dev else 'recusado'} para o perfil {perfil} (codigo {r2.returncode})")
    r = subprocess.run(["bash", os.path.join(RAIZ, "instalar.sh"), "--edicao", "workstation", "--sem-chromium", "--destino", os.path.join(tmp, "sem-perfil")], capture_output=True, text=True)
    confere(r.returncode != 0, "I1 a Workstation sem --perfil e recusada (nao ha perfil padrao com excecao)")
    confere("userns = 0" not in "".join(util(open(os.path.join(W, "sysctl/50-beta-userns-desenvolvimento.debian.conf")).read())), "I1 o sysctl de desenvolvimento nao e o de bloqueio")
    audit_txt = "\n".join(util(open(os.path.join(W, "audit/50-beta-userns.rules")).read()))
    confere(re.search(r"-S unshare\b.*a0&0x10000000.*-k beta-userns", audit_txt) is not None, "I1 auditoria de unshare com CLONE_NEWUSER (chave beta-userns)")
    confere(re.search(r"-w /usr/bin/newuidmap -p x -k beta-userns", audit_txt) is not None and re.search(r"-w /usr/bin/newgidmap -p x -k beta-userns", audit_txt) is not None, "I1 auditoria da execucao de newuidmap e newgidmap")
    confere(all(l.endswith("-k beta-userns") for l in audit_txt.splitlines()), "I1 toda regra de auditoria leva a chave beta-userns")

    # ------------------------------------------------------------------ I2
    def regras(arquivos):
        saida = []
        for p in sorted(arquivos, key=os.path.basename):  # o fagenrules junta por nome
            for l in util(open(p).read()):
                m = re.match(r"(allow|deny)(\w*)\s+perm=(\w+)\s+(.*?)\s*:\s*(.*)$", l)
                if m:
                    saida.append((m.group(1), m.group(2), m.group(3), m.group(4).strip(), m.group(5).strip()))
        return saida

    def decide(rs, area):
        for dec, sufixo, perm, suj, obj in rs:
            if perm not in ("execute", "any"):
                continue
            talvez = suj != "all"
            casa = True
            for tok in obj.split():
                if tok == "all":
                    continue
                m = re.match(r"dir=(\S+)$", tok)
                if m:
                    if not area.startswith(m.group(1)):
                        casa = False
                        break
                    continue
                talvez = True
            if not casa:
                continue
            if talvez:
                if dec == "allow":
                    return "allow?"
                continue
            return dec + sufixo
        return "allow"

    base_rs = glob.glob(os.path.join(RAIZ, "desktop/fapolicyd/rules.d/*.rules"))
    dev_rs = glob.glob(os.path.join(W, "fapolicyd/rules.d/*.rules"))
    comb = regras(base_rs + dev_rs)
    for area in ("/home/u/x", "/tmp/x", "/var/tmp/x", "/dev/shm/x", "/run/user/1000/x"):
        d_ = decide(comb, area)
        confere(d_.startswith("deny"), f"I2 fapolicyd com a regra da Workstation: execucao em {area.rsplit('/', 1)[0]}/ continua negada ({d_})")
    d_dev = decide(comb, "/srv/dev/u/prog")
    confere(d_dev == "allow_log", f"I2 execucao em /srv/dev e permitida e auditada (allow_log; resultado: {d_dev})")
    sem = decide(regras(base_rs), "/srv/dev/u/prog")
    confere(sem in ("allow?", "deny_log"), f"I2 sem a regra da Workstation, /srv/dev so executa o que e confiavel (resultado: {sem}); o allow_log incondicional e dela")
    confere(all(re.fullmatch(r"dir=/srv/dev/", o.replace(" ", "")) or False for _, _, _, _, o in regras(dev_rs)), "I2 toda regra da Workstation fala so de dir=/srv/dev/")
    confere(all(dec == "allow" and suf == "_log" for dec, suf, _, _, _ in regras(dev_rs)), "I2 toda regra da Workstation e allow_log (execucao auditada)")
    confere(os.path.basename(dev_rs[0]) > "05-beta-areas-gravaveis.rules" and os.path.basename(dev_rs[0]) < "90-deny-execute.rules", "I2 a regra fica entre a negacao das areas gravaveis e a negacao final")

    # ------------------------------------------------------------------ I3
    mnt = util(open(os.path.join(W, "montagem/systemd/srv-dev.mount")).read())
    opts = set(next((l.split("=", 1)[1] for l in mnt if l.startswith("Options=")), "").split(","))
    onde = next((l.split("=", 1)[1] for l in mnt if l.startswith("Where=")), "")
    confere({"nosuid", "nodev"} <= opts and "exec" not in opts, f"I3 srv-dev.mount tem nosuid e nodev ({sorted(opts)})")
    confere(onde == "/srv/dev", f"I3 srv-dev.mount monta /srv/dev (Where={onde})")
    confere(onde + "/" in {o.replace("dir=", "") for _, _, _, _, o in regras(dev_rs)}, "I3 a pasta da regra do fapolicyd e a da montagem")
    confere(onde not in ("/home", "/tmp", "/var/tmp", "/dev/shm", "/run/user"), "I3 a area de execucao nao e uma das areas com noexec")
    tf = util(open(os.path.join(W, "tmpfiles/beta-dev.conf")).read())
    confere(len(tf) == 1 and re.match(r"d /srv/dev 1777 root root", tf[0]) is not None, "I3 /srv/dev com bit sticky (cada usuario so na propria pasta)")
    pd = open(os.path.join(W, "profile.d/beta-dev.sh")).read()
    confere("mkdir -m 0700" in pd and 'CARGO_HOME="$d/cargo"' in pd, "I3 profile.d cria /srv/dev/<usuario> em 0700 e aponta os caches para la")

    # ------------------------------------------------------------------ I4
    tabela = {}
    for l in util(open(os.path.join(W, "usb/prazo-max-por-perfil.conf")).read()):
        k, v = l.split()
        tabela[k] = int(v)
    confere("padrao" in tabela and all(1 <= v <= 90 for v in tabela.values()), f"I4 teto de prazo de escrita USB: todos entre 1 e 90 dias ({tabela})")
    confere(all(p in tabela for p in PERFIS_WS), "I4 os quatro perfis tem teto proprio")
    helper = os.path.join(RAIZ, "desktop/armazenamento/libexec/usb-escrita-permitida")
    hoje = datetime.date(2026, 12, 20)
    for perfil in PERFIS_WS + ["administrativo"]:
        d = os.path.join(tmp, f"usb-{perfil}")
        r = instalar(d, perfil)
        teto_arq = os.path.join(d, "etc/beta/usb-escrita-prazo-max")
        esperado = tabela.get(perfil, tabela["padrao"])
        confere(r.returncode == 0 and os.path.isfile(teto_arq) and open(teto_arq).read().strip() == str(esperado), f"I4 instalar.sh grava o teto de {esperado} dias para {perfil}")
        for delta, deve in ((esperado, True), (esperado + 1, False)):
            exc = os.path.join(tmp, f"exc-{perfil}-{delta}"); os.makedirs(exc)
            open(os.path.join(exc, "a.conf"), "w").write(f"id=t\nvendor=0951\nproduct=1666\nate={hoje + datetime.timedelta(days=delta)}\n")
            env = dict(os.environ, BETA_USB_DIR=exc, BETA_USB_PRAZO_ARQ=teto_arq, BETA_HOJE=str(hoje))
            saida = subprocess.run(["sh", helper, "0951", "1666", "s"], capture_output=True, text=True, env=env).stdout.strip()
            confere((saida == "BETA_USB_ESCRITA=1") == deve, f"I4 [{perfil}] excecao a {delta} dias {'vale' if deve else 'e ignorada'} (teto {esperado}; saida '{saida}')")
    # sem arquivo de teto, o comportamento da D23 nao muda
    exc = os.path.join(tmp, "exc-sem-teto"); os.makedirs(exc)
    open(os.path.join(exc, "a.conf"), "w").write(f"id=t\nvendor=0951\nproduct=1666\nate={hoje + datetime.timedelta(days=400)}\n")
    env = dict(os.environ, BETA_USB_DIR=exc, BETA_USB_PRAZO_ARQ=os.path.join(tmp, "nao-existe"), BETA_HOJE=str(hoje))
    confere(subprocess.run(["sh", helper, "0951", "1666"], capture_output=True, text=True, env=env).stdout.strip() == "BETA_USB_ESCRITA=1", "I4 sem arquivo de teto a D23 continua como antes (Comum, Lite e Escolar)")
    ug = [l for p in sorted(glob.glob(os.path.join(RAIZ, "desktop/usbguard/camada-comum/*.conf")) + glob.glob(os.path.join(RAIZ, "desktop/usbguard/edicoes/workstation/*.conf")), key=os.path.basename) for l in util(open(p).read())]
    alw08 = [l for l in ug if l.startswith("allow") and "08:" in l]
    confere(alw08 == ["allow with-interface equals { 08:*:* }"], "I4 USBGuard [workstation]: armazenamento so como classe 08 pura")
    ult_reject = max(i for i, l in enumerate(ug) if l.startswith("reject"))
    confere(ug.index(alw08[0]) > ult_reject, "I4 USBGuard [workstation]: o allow de armazenamento vem depois de todo reject")
    confere(not any(re.search(r"\b(02|0a|e0|ff):", l) for l in ug if l.startswith("allow")), "I4 USBGuard [workstation]: nenhuma classe de rede nem especifica de fabricante e permitida")
    confere(any("reject" in l and "08:*:* 03:*:*" in l for l in ug), "I4 USBGuard [workstation]: armazenamento com HID continua rejeitado")

    # ------------------------------------------------------------------ I5
    saidas = {}
    for ed in ("comum", "workstation"):
        s = os.path.join(tmp, "nav-" + ed)
        r = subprocess.run([sys.executable, os.path.join(RAIZ, "chromium/render.py"), "--edicao", ed, "--vars", os.path.join(RAIZ, "chromium/exemplo.env"), "--saida", s], capture_output=True, text=True)
        confere(r.returncode == 0, f"I5 render.py [{ed}] executa")
        efetivas = {}
        for p in sorted(glob.glob(os.path.join(s, "managed", "*.json"))):
            efetivas.update(json.load(open(p)))
        saidas[ed] = efetivas
    confere(bool(saidas.get("comum")) and saidas.get("comum") == saidas.get("workstation"), "I5 politicas do Chromium da Workstation iguais as da Comum (navegador nao muda)")
    confere("*" in (saidas.get("workstation", {}).get("ExtensionInstallBlocklist") or []) and saidas.get("workstation", {}).get("DeveloperToolsAvailability") == 2, "I5 Workstation: extensoes bloqueadas por padrao e DevTools bloqueado")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print(f"\nResumo Workstation: {len(falhas)} falha(s)")
sys.exit(1 if falhas else 0)
