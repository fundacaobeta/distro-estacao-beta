#!/usr/bin/env python3
r"""Roda cada linha de amostras/ no wazuh-logtest-legacy (dentro do conteiner do Wazuh) e confere regra e nivel.
Uso (no conteiner): rodar_logtest.py PASTA_AMOSTRAS PASTA_WAZUH   (PASTA_WAZUH tem local_decoder.xml e local_rules.xml)"""
import re, shutil, subprocess, sys, os
amostras, wazuh = sys.argv[1], sys.argv[2]
shutil.copy(f"{wazuh}/local_decoder.xml", "/var/ossec/etc/decoders/local_decoder.xml")
shutil.copy(f"{wazuh}/local_rules.xml", "/var/ossec/etc/rules/local_rules.xml")
t = subprocess.run(["/var/ossec/bin/wazuh-logtest-legacy", "-t"], capture_output=True, text=True)
if t.returncode != 0:
    print("FALHA: configuracao do Wazuh invalida\n" + t.stdout + t.stderr); sys.exit(1)
print("OK    wazuh-logtest -t: decoders e regras locais carregam sem erro")
falhas = 0
linhas = {}
for nome in sorted(set(l.split("\t")[0] for l in open(f"{amostras}/esperado.tsv") if not l.startswith("#"))):
    linhas[nome] = open(f"{amostras}/{nome}", errors="replace").read().splitlines()
for l in open(f"{amostras}/esperado.tsv"):
    if l.startswith("#") or not l.strip(): continue
    arq, n, regra, nivel = l.split()
    entrada = linhas[arq][int(n) - 1]
    r = subprocess.run(["/var/ossec/bin/wazuh-logtest-legacy", "-v"], input=entrada + "\n", capture_output=True, text=True)
    s = r.stdout + r.stderr
    m_r = re.search(r"Rule id: '(\d+)'", s); m_l = re.search(r"Level: '(\d+)'", s)
    host = re.search(r"hostname: '([^']*)'", s); ts = re.search(r"timestamp: '([^']*)'", s)
    obt_r = m_r.group(1) if m_r else "-"; obt_l = m_l.group(1) if m_l else "-"
    ok = (obt_r == regra and obt_l == nivel)
    if ok and arq.endswith(".log") and not entrada.startswith("type="):  # o JSONL (.jsonl) nao traz maquina nem horario
        ok = bool(host and host.group(1) == "estacao-01" and ts and ts.group(1))   # CA8: maquina e horario
    if not ok: falhas += 1
    desc = re.search(r"Description: '([^']*)'", s)
    print(f"{'OK   ' if ok else 'FALHA'} {arq}:{n} regra {obt_r} nivel {obt_l} (esperado {regra}/{nivel}) {desc.group(1) if desc else ''}")
    if not ok: print(s[-1800:])
# Regras de frequencia: varias linhas na mesma sessao do logtest; a ultima deve subir de nivel.
def sessao(linhas_in):
    r = subprocess.run(["/var/ossec/bin/wazuh-logtest-legacy", "-v"], input="\n".join(linhas_in) + "\n", capture_output=True, text=True)
    blocos = (r.stdout + r.stderr).split("**Phase 1")[1:]
    return [re.search(r"Rule id: '(\d+)'", b).group(1) if re.search(r"Rule id: '(\d+)'", b) else "-" for b in blocos]
casos = [("5 negacoes do fapolicyd do mesmo usuario em 2 min", linhas["fapolicyd-syslog.log"][:1] * 5, "100511"),
         ("10 entradas negadas do mesmo IP em 1 min", linhas["kernel-nft.log"][3:4] * 10, "100575"),
         ("3 deteccoes do antivirus em 10 min", linhas["beta-av.log"][:1] * 3, "100585")]
for nome, entrada, esperado in casos:
    ids = sessao(entrada)
    ok = bool(ids) and ids[-1] == esperado and ids[0] != esperado
    if not ok: falhas += 1
    print(f"{'OK   ' if ok else 'FALHA'} frequencia: {nome}: regras {ids} (ultima esperada {esperado})")
print(f"logtest: {falhas} falha(s)")
sys.exit(1 if falhas else 0)
