#!/usr/bin/env python3
"""Invariantes da edicao Escolar (spec setores/perfil-escola, R2 e R5; D24; D33). Sem rede, sem Docker, sem root.

1. instalar.sh: a sessao descartavel e as travas de aluno so entram na Escolar com perfil de aluno
   (`escola`, ou sem --perfil: falha fechada). `escola-professor` e `escola-secretaria` saem iguais a Comum,
   byte a byte, e Lite e Comum nao recebem nada da Escolar.
2. Drop-in de user-runtime-dir@: abre o home antes da sessao, fecha depois da ultima e exige /home montado antes.
3. aluno-home, executado com comandos simulados no PATH (sem montar nada de verdade):
   so o grupo exato beta-aluno ganha tmpfs; opcoes noexec,nosuid,nodev e modo 0700; home fora de /home falha;
   falha do mount falha a sessao; professor, root e UID sem conta nao sao tocados; fechar desmonta.
4. logind sem atraso para derrubar o usuario e grupo beta-aluno declarado por sysusers.
Uso: validar_escolar.py [RAIZ_DE_POLITICAS]. Codigo 1 se houver falha.
"""
import filecmp
import os
import shutil
import stat
import subprocess
import sys
import tempfile

RAIZ = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
SD = os.path.join(RAIZ, "desktop/sessao-descartavel")
falhas = []


def confere(ok, msg):
    print(("OK    " if ok else "FALHA ") + msg)
    if not ok:
        falhas.append(msg)


def util(caminho):
    return [l.strip() for l in open(caminho, encoding="utf-8") if l.strip() and not l.lstrip().startswith("#")]


ALUNO = ["usr/libexec/beta/aluno-home", "etc/systemd/system/user-runtime-dir@.service.d/20-beta-aluno-home.conf",
         "etc/systemd/logind.conf.d/50-beta-sessao-aluno.conf", "usr/lib/sysusers.d/beta-aluno.conf"]
TRAVAS_ALUNO = ["etc/polkit-1/rules.d/50-beta-escolar.rules"]


def instalar(destino, *args):
    os.makedirs(os.path.join(destino, "etc"), exist_ok=True)
    open(os.path.join(destino, "etc/os-release"), "w").write("ID=debian\n")
    return subprocess.run(["bash", os.path.join(RAIZ, "instalar.sh"), "--destino", destino] + list(args), capture_output=True, text=True)


def arvore(d):
    r = {}
    for raiz, _, nomes in os.walk(d):
        for n in nomes:
            p = os.path.join(raiz, n)
            r[os.path.relpath(p, d)] = (open(p, "rb").read(), stat.S_IMODE(os.stat(p).st_mode))
    return r


# 1. instalar.sh por edicao e perfil ----------------------------------------------------------------------
tmp = tempfile.mkdtemp(prefix="beta-escolar-")
try:
    casos = {"escolar": ["--edicao", "escolar"], "escolar-escola": ["--edicao", "escolar", "--perfil", "escola"],
             "escolar-desconhecido": ["--edicao", "escolar", "--perfil", "laboratorio"],
             "escolar-professor": ["--edicao", "escolar", "--perfil", "escola-professor"],
             "escolar-secretaria": ["--edicao", "escolar", "--perfil", "escola-secretaria"],
             "comum": ["--edicao", "comum"], "lite": ["--edicao", "lite"], "comum-escola": ["--edicao", "comum", "--perfil", "escola"]}
    arv = {}
    for nome, args in casos.items():
        d = os.path.join(tmp, nome)
        r = instalar(d, *args)
        confere(r.returncode == 0, f"instalar.sh {' '.join(args)}: instala" + (f" ({(r.stderr or r.stdout).strip()[:200]})" if r.returncode else ""))
        arv[nome] = arvore(d)
    for nome in ("escolar", "escolar-escola", "escolar-desconhecido"):
        falta = [f for f in ALUNO + TRAVAS_ALUNO if f not in arv[nome]]
        confere(not falta, f"[{nome}] aluno (ou perfil ausente/desconhecido, falha fechada) recebe sessao descartavel e travas de aluno" + (f": falta {falta}" if falta else ""))
        confere(arv[nome].get(ALUNO[0], (b"", 0))[1] == 0o755, f"[{nome}] aluno-home 0755")
        confere(all(arv[nome].get(f, (b"", 0))[1] == 0o644 for f in ALUNO[1:]), f"[{nome}] drop-in, logind e sysusers 0644")
    for nome in ("escolar-professor", "escolar-secretaria", "comum", "lite", "comum-escola"):
        vazou = [f for f in ALUNO + TRAVAS_ALUNO if f in arv[nome]]
        confere(not vazou, f"[{nome}] sem sessao descartavel nem travas de aluno" + (f": {vazou}" if vazou else ""))
    for nome in ("escolar-professor", "escolar-secretaria"):
        dif = sorted(k for k in set(arv[nome]) | set(arv["comum"]) if arv[nome].get(k) != arv["comum"].get(k))
        confere(not dif, f"[{nome}] D24: instalacao identica a da Comum (navegador, polkit, USBGuard)" + (f": difere em {dif[:4]}" if dif else ""))
    dif = sorted(k for k in arv["escolar"] if arv["escolar"][k] != arv["escolar-escola"].get(k))
    confere(not dif and set(arv["escolar"]) == set(arv["escolar-escola"]), "Escolar sem --perfil = perfil escola (aluno)")
    ug = arv["escolar"].get("etc/usbguard/rules.d/50-perfil.conf", (b"", 0))[0].decode()
    alw = [l for l in ug.splitlines() if l.startswith("allow")]
    confere(ug and not any("07:" in l for l in alw) and [l for l in alw if "08:" in l] == ["allow with-interface equals { 08:*:* }"],
            "[escolar aluno] USBGuard com armazenamento so como classe 08 pura (so leitura, D23) e sem impressora USB (07)")
    r = instalar(os.path.join(tmp, "ruim"), "--edicao", "escolar", "--perfil", "escola;id")
    confere(r.returncode == 2, "instalar.sh recusa --perfil com caractere invalido")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

# 2. drop-in ---------------------------------------------------------------------------------------------
dropin = util(os.path.join(SD, "systemd/user-runtime-dir@.service.d/20-beta-aluno-home.conf"))
confere("ExecStartPre=/usr/libexec/beta/aluno-home abrir %i" in dropin, "drop-in: abre o home ANTES da sessao (ExecStartPre, falha impede a sessao)")
confere("ExecStopPost=/usr/libexec/beta/aluno-home fechar %i" in dropin, "drop-in: fecha o home depois da ultima sessao (ExecStopPost)")
confere(any(l.startswith("RequiresMountsFor=") and "/home" in l.split("=", 1)[1].split() for l in dropin),
        "drop-in: RequiresMountsFor=/home (o tmpfs fica por cima da montagem de /home, nao embaixo)")
confere(not any(l.startswith("ExecStartPre=-") or l.startswith("ExecStartPre=!") for l in dropin), "drop-in: sem '-' (erro ignorado) no ExecStartPre")
logind = util(os.path.join(SD, "systemd/logind.conf.d/50-beta-sessao-aluno.conf"))
confere("[Login]" in logind and "UserStopDelaySec=0" in logind, "logind: UserStopDelaySec=0 (home some no logout, novo login comeca limpo)")
confere(any(l.split()[:2] == ["g", "beta-aluno"] for l in util(os.path.join(SD, "sysusers/beta-aluno.conf"))), "sysusers: grupo beta-aluno declarado")

# 3. aluno-home com comandos simulados ------------------------------------------------------------------
STUBS = {
    # getent passwd UID -> linha de FAKE_PASSWD
    "getent": 'grep "^[^:]*:[^:]*:$2:" "$FAKE_PASSWD" || exit 2',
    "id": 'u=$2; grep "[:,]$u\\(,\\|$\\)" "$FAKE_GROUP" | cut -d: -f1 | tr "\\n" " "; echo',
    "mountpoint": 'grep -qx "$2" "$FAKE_ESTADO/montados" 2>/dev/null',
    "mount": 'echo "mount $*" >> "$FAKE_ESTADO/log"; [ -z "${FAKE_MOUNT_FALHA:-}" ] || exit 32; eval "alvo=\\${$#}"; echo "$alvo" >> "$FAKE_ESTADO/montados"',
    "umount": 'echo "umount $*" >> "$FAKE_ESTADO/log"; eval "alvo=\\${$#}"; grep -vx "$alvo" "$FAKE_ESTADO/montados" > "$FAKE_ESTADO/m2" 2>/dev/null; mv "$FAKE_ESTADO/m2" "$FAKE_ESTADO/montados"',
    "mkdir": 'echo "mkdir $*" >> "$FAKE_ESTADO/log"',
    "cp": 'echo "cp $*" >> "$FAKE_ESTADO/log"',
    "chown": 'echo "chown $*" >> "$FAKE_ESTADO/log"',
    "chmod": 'echo "chmod $*" >> "$FAKE_ESTADO/log"',
    "find": 'echo "find $*" >> "$FAKE_ESTADO/log"',
}
t = tempfile.mkdtemp(prefix="beta-escolar-stub-")
try:
    b = os.path.join(t, "bin"); os.makedirs(b)
    for n, corpo in STUBS.items():
        p = os.path.join(b, n)
        open(p, "w").write("#!/bin/sh\n" + corpo + "\n"); os.chmod(p, 0o755)
    for n in ("sh", "cut", "tr", "grep", "echo", "cat", "mv", "test", "[", "printf"):
        w = shutil.which(n)
        if w and not os.path.exists(os.path.join(b, n)):
            os.symlink(w, os.path.join(b, n))
    open(os.path.join(t, "passwd"), "w").write(
        "root:x:0:0::/root:/bin/sh\naluno:x:1000:1000::/home/aluno:/bin/sh\nprofessor:x:1001:1001::/home/professor:/bin/sh\n"
        "fora:x:1002:1002::/srv/fora:/bin/sh\nparecido:x:1003:1003::/home/parecido:/bin/sh\ntraversal:x:1004:1004::/home/../etc:/bin/sh\n")
    open(os.path.join(t, "group"), "w").write("beta-aluno:x:996:aluno,fora,traversal,root\nbeta-aluno-antigo:x:997:parecido\nbeta-ti:x:998:professor\n")
    script = os.path.join(SD, "libexec/aluno-home")

    def roda(acao, uid, **extra):
        e = os.path.join(t, "estado"); shutil.rmtree(e, ignore_errors=True); os.makedirs(e)
        for linha in extra.pop("montados", []):
            open(os.path.join(e, "montados"), "a").write(linha + "\n")
        env = {"PATH": b, "FAKE_PASSWD": os.path.join(t, "passwd"), "FAKE_GROUP": os.path.join(t, "group"), "FAKE_ESTADO": e}
        env.update(extra)
        r = subprocess.run(["sh", script, acao, str(uid)], env=env, capture_output=True, text=True)
        log = open(os.path.join(e, "log")).read() if os.path.exists(os.path.join(e, "log")) else ""
        return r.returncode, log

    rc, log = roda("abrir", 1000)
    mnt = [l for l in log.splitlines() if l.startswith("mount ")]
    confere(rc == 0 and len(mnt) == 1 and " -t tmpfs " in mnt[0] and mnt[0].endswith(" /home/aluno"), "aluno-home: aluno ganha um tmpfs em /home/aluno")
    opts = set(mnt[0].split(" -o ", 1)[1].split()[0].split(",")) if mnt and " -o " in mnt[0] else set()
    confere({"nosuid", "nodev", "noexec", "mode=0700", "uid=1000", "gid=1000"} <= opts, f"aluno-home: tmpfs com noexec,nosuid,nodev, modo 0700 e dono do aluno ({sorted(opts)})")
    confere(any(o.startswith("size=") for o in opts), "aluno-home: tmpfs com limite de tamanho (size=)")
    confere("chmod 0700 /home/aluno" in log and log.find("chmod 0700") > log.find("cp "), "aluno-home: modo 0700 reaplicado depois de copiar /etc/skel")
    rc, log = roda("abrir", 1000, BETA_ALUNO_HOME_MB="1g")
    confere(rc != 0 and "mount " not in log, "aluno-home: tamanho invalido recusado")
    rc, log = roda("abrir", 1000, montados=["/home/aluno"])
    confere(rc == 0 and log.find("umount") >= 0 and log.find("umount") < log.find("mount -t"), "aluno-home: resto de sessao anterior e desmontado antes do novo tmpfs")
    rc, log = roda("abrir", 1000, FAKE_MOUNT_FALHA="1")
    confere(rc != 0, "aluno-home: se o tmpfs nao monta, abrir falha (a sessao do aluno nao abre em disco)")
    for uid, quem in ((1001, "professor"), (0, "root (mesmo se posto no grupo beta-aluno por engano)"), (1003, "grupo de nome parecido (beta-aluno-antigo)"), (59999, "UID sem conta")):
        rc, log = roda("abrir", uid)
        confere(rc == 0 and "mount " not in log, f"aluno-home: {quem} nao e tocado")
    for uid, quem in ((1002, "home fora de /home"), (1004, "home com ..")):
        rc, log = roda("abrir", uid)
        confere(rc != 0 and "mount " not in log, f"aluno-home: {quem} recusado sem montar")
    for uid in ("", "x;id", "-1"):
        rc, log = roda("abrir", uid)
        confere(rc == 2 and not log, f"aluno-home: UID invalido {uid!r} recusado")
    rc, log = roda("apagar", 1000)
    confere(rc == 2 and not log, "aluno-home: acao desconhecida recusada")
    rc, log = roda("fechar", 1000, montados=["/home/aluno"])
    confere(rc == 0 and "umount" in log and "find /tmp" in log and "-user 1000" in log, "aluno-home: fechar desmonta o home e limpa /tmp e /var/tmp do aluno")
    rc, log = roda("fechar", 1001, montados=["/home/professor"])
    confere(rc == 0 and not log, "aluno-home: fechar nao mexe no professor")
finally:
    shutil.rmtree(t, ignore_errors=True)

print(f"\nResumo Escolar: {len(falhas)} falha(s)")
sys.exit(1 if falhas else 0)
