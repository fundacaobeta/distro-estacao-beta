#!/usr/bin/env python3
"""Validacao estatica dos eventos da Beta (sem Docker, sem rede, so biblioteca padrao).
Confere: XML bem formado, IDs de regra, referencias, cobertura por amostra, regras do auditd, privacidade (R14),
coerencia com as politicas de fapolicyd e USBGuard. Uso: validar_estatico.py PASTA_EVENTOS"""
import re, sys, os, glob
import xml.etree.ElementTree as ET
aqui = sys.argv[1]; pol = os.path.dirname(aqui)
falhas = 0
def ok(m): print("OK   ", m)
def falha(m):
    global falhas; falhas += 1; print("FALHA", m)
def aviso(m): print("AVISO", m)

def carrega(p):
    t = open(p, encoding="utf-8").read()
    t = re.sub(r"<\?xml[^>]*\?>", "", t)
    return ET.fromstring("<raiz>" + t + "</raiz>")

# 1. XML bem formado
for a in ("wazuh/local_decoder.xml", "wazuh/local_rules.xml", "wazuh/ossec-localfile.conf", "wazuh/ossec-syscheck.conf"):
    try: carrega(f"{aqui}/{a}"); ok(f"{a}: XML bem formado")
    except ET.ParseError as e: falha(f"{a}: {e}")

# 2. Regras: IDs unicos na faixa da Beta, nivel valido, descricao, referencias
raiz = carrega(f"{aqui}/wazuh/local_rules.xml")
regras = {}
for r in raiz.iter("rule"):
    i = int(r.get("id")); n = int(r.get("level"))
    if i in regras: falha(f"regra {i} duplicada")
    regras[i] = r
    if not 100500 <= i <= 100599: falha(f"regra {i} fora da faixa 100500-100599")
    if not 0 <= n <= 15: falha(f"regra {i} com nivel {n}")
    if r.find("description") is None or not (r.findtext("description") or "").strip(): falha(f"regra {i} sem descricao")
ok(f"{len(regras)} regras locais, IDs unicos na faixa 100500-100599")
NATIVAS = {5401, 5402, 5403, 5405, 5406, 80700, 4100, 550, 553, 554}  # existem no Wazuh 4.14 (conferido no logtest)
for i, r in regras.items():
    for tag in ("if_sid", "if_matched_sid"):
        for e in r.findall(tag):
            for ref in re.split(r"[,\s]+", e.text.strip()):
                if ref and int(ref) not in regras and int(ref) not in NATIVAS: falha(f"regra {i}: {tag} {ref} desconhecida")
ok("referencias if_sid resolvem (locais ou nativas conhecidas)")

# 3. Cobertura: toda regra tem amostra no esperado.tsv (menos as listadas)
cobertas = {int(l.split()[2]) for l in open(f"{aqui}/amostras/esperado.tsv") if l.strip() and not l.startswith("#")}
cobertas |= {100511, 100575}   # cobertas pelo teste de frequencia (rodar_logtest.py)
sem = {100565: "syscheck: evento nasce no agente, o logtest nao o reproduz", 100570: "regra-pai sem alerta"}
for i in sorted(regras):
    if i not in cobertas and i not in sem: falha(f"regra {i} sem amostra em amostras/esperado.tsv")
for i, m in sem.items(): aviso(f"regra {i} sem amostra: {m}")
ok("toda regra com alerta tem amostra e resultado esperado")

# 4. Arquivos de amostra existem
for l in open(f"{aqui}/amostras/esperado.tsv"):
    if l.strip() and not l.startswith("#"):
        a, n = l.split()[:2]
        arq = f"{aqui}/amostras/{a}"
        if not os.path.exists(arq) or len(open(arq, errors="replace").read().splitlines()) < int(n): falha(f"amostra {a}:{n} inexistente")
ok("amostras citadas existem")

# 5. Privacidade (R14, CA10): amostras sem URL, e-mail, caminho de conteudo
for f in glob.glob(f"{aqui}/amostras/*.log"):
    t = open(f, errors="replace").read()
    if re.search(r"https?://|www\.|@[a-z0-9-]+\.[a-z]{2,}|\.(docx?|xlsx?|pdf|odt)\b", t, re.I): falha(f"{os.path.basename(f)}: URL, e-mail ou nome de documento na amostra")
ok("amostras sem URL, e-mail nem nome de documento (R14, CA10)")
dec = open(f"{aqui}/wazuh/local_decoder.xml").read()
if re.search(r"url|referer|title|screenshot|conteudo", re.sub(r"<!--.*?-->", "", dec, flags=re.S), re.I): falha("decoder extrai campo de conteudo")
else: ok("decoders nao extraem URL, titulo, tela nem conteudo")

# 6. auditd: cada linha tem formato valido; as chaves usadas existem nas regras do Wazuh
chaves = set()
for n, l in enumerate(open(f"{aqui}/auditd/beta-seguranca.rules"), 1):
    l = l.strip()
    if not l or l.startswith("#"): continue
    if re.fullmatch(r"-D|-b \d+|-f [012]|-e [012]", l): continue
    m = re.fullmatch(r"-w \S+ -p [rwxa]+ -k (beta-[a-z]+)", l)
    if m: chaves.add(m.group(1)); continue
    m = re.fullmatch(r"-a always,exit( -F \S+)+ -S \S+( -F \S+)* -k (beta-[a-z]+)", l)
    if m: chaves.add(m.group(3)); continue
    falha(f"auditd linha {n} fora do formato: {l}")
usadas = set(re.findall(r"\^(beta-[a-z]+)\$", open(f"{aqui}/wazuh/local_rules.xml").read()))
if chaves != usadas: falha(f"chaves do auditd {sorted(chaves)} diferem das chaves das regras do Wazuh {sorted(usadas)}")
else: ok(f"auditd: formato valido e chaves {sorted(chaves)} iguais as das regras do Wazuh")
# diretorios vigiados cobrem os de politica da Beta
vig = open(f"{aqui}/auditd/beta-seguranca.rules").read()
for d in ("/etc/chromium/policies/", "/etc/fapolicyd/", "/etc/usbguard/", "/etc/polkit-1/rules.d/", "/etc/sudoers.d/", "/etc/dconf/"):
    if f"-w {d} " not in vig: falha(f"auditd nao vigia {d}")
ok("auditd vigia chromium, fapolicyd, usbguard, polkit, sudoers e dconf")

# 7. Coerencia com as politicas dos outros diretorios (so leitura)
conf = open(f"{pol}/desktop/fapolicyd/fapolicyd.conf.parte").read()
if "syslog_format = rule,dec,perm,auid,pid,exe,:,path,ftype,trust" in conf: ok("syslog_format do fapolicyd e o que o decoder espera")
else: falha("syslog_format do fapolicyd mudou: ajustar beta-fapolicyd-decisao")
rules = "".join(open(f).read() for f in glob.glob(f"{pol}/desktop/fapolicyd/rules.d/*.rules"))
if re.search(r"^deny_(log|syslog)\b", rules, re.M): ok("ha regra deny_log ou deny_syslog: o fapolicyd escreve no syslog")
else: aviso("as regras do fapolicyd usam so deny_audit: pela fapolicyd.rules(5) isso gera registro FANOTIFY no audit.log (sem caminho) e NAO linha de syslog; para o evento com caminho use deny_log (ver README, ajustes sugeridos)")
ug = open(f"{pol}/desktop/usbguard/usbguard-daemon.conf").read()
if re.search(r"^AuditBackend=LinuxAudit", ug, re.M): ok("USBGuard usa AuditBackend=LinuxAudit: os eventos vao ao audit.log (regras 100520-100522)")
else: falha("AuditBackend do USBGuard mudou: ajustar as regras do USB")
if "--log-level=notice" in open(f"{pol}/desktop/polkit/camada-comum/polkit.service.d/10-beta-log.conf").read(): ok("polkitd sobe com log, entao o polkit.log chega ao journal")
lf = open(f"{aqui}/wazuh/ossec-localfile.conf").read()
for p in ("sudo", "pkexec", "polkitd", "fapolicyd", "usbguard-daemon"):
    if p not in lf: falha(f"ossec-localfile.conf nao coleta {p}")
if "beta-nft" not in lf or "audit.log" not in lf: falha("ossec-localfile.conf sem nftables ou audit.log")
else: ok("ossec-localfile.conf coleta sudo, pkexec, polkitd, fapolicyd, usbguard, nftables e audit.log")
# nftables: prefixo usado no modelo existe nas regras
nft = open(f"{pol}/rede/nftables/beta.nft.modelo").read() if os.path.exists(f"{pol}/rede/nftables/beta.nft.modelo") else ""
for r in ("dns-externo", "doh", "vpn", "entrada-negada", "saida-escolar-negada"):
    if f"beta-nft:{r} " not in nft: falha(f"modelo do nftables sem o prefixo beta-nft:{r}")
ok("todo prefixo beta-nft:* das regras existe no modelo do nftables")

# 8. README cita cada regra
rd = open(f"{aqui}/README.md").read()
for i in regras:
    if str(i) not in rd: falha(f"README sem a regra {i}")
ok("README mapeia todas as regras")
print(f"eventos estatico: {falhas} falha(s)")
sys.exit(1 if falhas else 0)
