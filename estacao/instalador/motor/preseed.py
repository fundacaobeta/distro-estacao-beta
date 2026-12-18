#!/usr/bin/env python3
"""Gera o preseed do debian-installer (Debian 13) a partir do manifesto beta.instalacao/v1.

So formata: nao decide nada (a decisao ja esta no manifesto) e nao guarda segredo. O manifesto
inteiro vai dentro do preseed (base64) e o `preseed/late_command` o grava em
/etc/estacao-beta/instalacao.json do sistema instalado, com o selo sha256 ao lado, para o
beta-firstboot validar e aplicar a politica no primeiro boot (mesmo contrato do caminho bootc).

Chaves usadas = as do exemplo oficial https://www.debian.org/releases/trixie/example-preseed.txt
(lista em preseed-chaves-debian13.txt, conferida por motor/testes/test_preseed.py). O que nao
esta nessa lista sai marcado "(nao verificado)" no proprio arquivo gerado.

Uso: preseed.py MANIFESTO [--saida ARQ] [--disco /dev/X] [--hostname H] [--dominio D]
                          [--espelho HOST] [--repo-apt URL] [--ti-usuario U --ti-senha-crypt-env VAR]
Sem --disco o instalador pergunta o disco quando houver mais de um (nunca escolhe sozinho).
A senha da conta da TI nunca entra no manifesto: vem de uma variavel de ambiente (hash crypt(3)).
"""
import argparse
import base64
import hashlib
import json
import os
import re
import sys
from pathlib import Path
from urllib.parse import urlparse

CHAVES = Path(__file__).resolve().parent / "preseed-chaves-debian13.txt"
# tarefas do tasksel por desktop. Nomes de tarefa NAO conferidos no Debian 13.
TAREFAS = {"lite": "xfce-desktop", "comum": "kde-desktop"}
NAO_VERIFICADO = "(nao verificado)"


class ErroPreseed(Exception):
    pass


def _linha(dono, chave, tipo, valor=""):
    return "%s %s %s%s" % (dono, chave, tipo, (" " + valor) if valor != "" else "")


def dominio_do_endpoint(endpoint):
    host = (urlparse(endpoint or "").hostname or "").lower()
    partes = host.split(".")
    return ".".join(partes[1:]) if len(partes) > 2 else host


def gerar(manifesto_bytes, disco=None, hostname=None, dominio=None, espelho="deb.debian.org",
          repo_apt=None, ti_usuario=None, ti_senha_crypt=None):
    """Devolve o texto do preseed. `manifesto_bytes` sao os bytes EXATOS do arquivo do manifesto."""
    m = json.loads(manifesto_bytes.decode("utf-8"))
    c = m["configuracao"]
    if c["motor"] != "preseed" or c["base"] != "debian":
        raise ErroPreseed("o manifesto e da base %s (motor %s), nao do debian/preseed" % (c["base"], c["motor"]))
    if any(a["gravidade"] == "bloqueio" for a in c["avisos"]):
        raise ErroPreseed("manifesto com bloqueio: nao gera preseed")
    if disco is not None and not re.fullmatch(r"/dev/[A-Za-z0-9/_.-]+", disco):
        raise ErroPreseed("disco invalido: %r" % disco)
    if bool(ti_usuario) != bool(ti_senha_crypt):
        raise ErroPreseed("--ti-usuario e a senha (hash crypt) vao juntos")
    if ti_usuario and not re.fullmatch(r"[a-z][a-z0-9_-]{1,30}", ti_usuario):
        raise ErroPreseed("nome de usuario invalido")
    if ti_senha_crypt and not re.fullmatch(r"\$[0-9a-z]+\$[^\s]+", ti_senha_crypt):
        raise ErroPreseed("a senha deve ser um hash crypt(3) ($id$sal$hash), nunca texto puro")
    if not re.fullmatch(r"[A-Za-z0-9.-]+", espelho):
        raise ErroPreseed("espelho invalido")
    if repo_apt is not None and not re.fullmatch(r"https://[A-Za-z0-9./_:-]+( [A-Za-z0-9._-]+)*", repo_apt):
        raise ErroPreseed("repo-apt invalido (use https://host/caminho suite componentes)")
    ed = c["edicao_desktop"]
    hostname = hostname or ("beta-" + m["origem"]["id_maquina"][:8])
    if not re.fullmatch(r"[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?", hostname):
        raise ErroPreseed("hostname invalido")
    dominio = dominio if dominio is not None else dominio_do_endpoint(c["tenant"].get("endpoint_implantacao"))
    if dominio and not re.fullmatch(r"[a-z0-9.-]+", dominio):
        raise ErroPreseed("dominio invalido")
    selo = hashlib.sha256(manifesto_bytes).hexdigest()
    b64 = base64.b64encode(manifesto_bytes).decode("ascii")
    pacotes = ["chromium", "python3", "python3-yaml"]
    if repo_apt:
        pacotes.append("estacao-beta-firstboot")

    L = ["#_preseed_V1",
         "# Preseed da Estacao Beta (Debian 13), GERADO do manifesto beta.instalacao/v1. Nao edite a mao.",
         "# perfil=%s edicao=%s desktop=%s hash_configuracao=%s" % (c["perfil"]["id"], c["edicao"], ed, m["hash_configuracao"]),
         "# Politica: o beta-firstboot aplica estacao/politicas/instalar.sh --edicao %s%s." % (c["edicao"], (" --perfil " + c["perfil"]["id"]) if c["edicao"] == "workstation" else ""),
         "# Sem segredo neste arquivo: o manifesto nao tem, e a conta da TI so entra com hash crypt(3).",
         "",
         "### Localizacao",
         _linha("d-i", "debian-installer/locale", "string", "pt_BR.UTF-8"),
         _linha("d-i", "keyboard-configuration/xkb-keymap", "select", "br"),
         "",
         "### Rede e espelho",
         _linha("d-i", "netcfg/choose_interface", "select", "auto"),
         _linha("d-i", "netcfg/get_hostname", "string", hostname),
         _linha("d-i", "netcfg/get_domain", "string", dominio or "unassigned-domain"),
         _linha("d-i", "mirror/country", "string", "manual"),
         _linha("d-i", "mirror/http/hostname", "string", espelho),
         _linha("d-i", "mirror/http/directory", "string", "/debian"),
         _linha("d-i", "mirror/http/proxy", "string"),
         "",
         "### Contas: sem root e, por padrao, sem usuario local (ingresso no dominio no primeiro boot).",
         _linha("d-i", "passwd/root-login", "boolean", "false")]
    if ti_usuario:
        L += [_linha("d-i", "passwd/make-user", "boolean", "true"),
              _linha("d-i", "passwd/user-fullname", "string", "TI"),
              _linha("d-i", "passwd/username", "string", ti_usuario),
              _linha("d-i", "passwd/user-password-crypted", "password", ti_senha_crypt)]
    else:
        L.append(_linha("d-i", "passwd/make-user", "boolean", "false"))
    L += ["",
          "### Relogio",
          _linha("d-i", "clock-setup/utc", "boolean", "true"),
          _linha("d-i", "time/zone", "string", "America/Sao_Paulo"),
          _linha("d-i", "clock-setup/ntp", "boolean", "true"),
          "",
          "### Disco: apaga o disco inteiro quando --disco e dado (manifesto: disco.apagar=%s)." % str(c["disco"]["apagar"]).lower(),
          "# O sistema de arquivos do manifesto (%s) vale para o bootc; aqui fica o padrao do instalador." % c["disco"]["sistema_arquivos"]]
    if disco:
        L.append(_linha("d-i", "partman-auto/disk", "string", disco))
    else:
        L.append("# sem --disco: o instalador pergunta o disco se houver mais de um")
    L += [_linha("d-i", "partman-auto/method", "string", "regular"),
          _linha("d-i", "partman-lvm/device_remove_lvm", "boolean", "true"),
          _linha("d-i", "partman-md/device_remove_md", "boolean", "true"),
          _linha("d-i", "partman-auto/choose_recipe", "select", "atomic"),
          _linha("d-i", "partman-partitioning/confirm_write_new_label", "boolean", "true"),
          _linha("d-i", "partman/choose_partition", "select", "finish"),
          _linha("d-i", "partman/confirm", "boolean", "true"),
          _linha("d-i", "partman/confirm_nooverwrite", "boolean", "true"),
          "",
          "### Pacotes: desktop da edicao (%s) e o minimo; os modulos do perfil vem do pacote do tenant." % ed,
          "# Nome da tarefa do tasksel %s." % NAO_VERIFICADO,
          _linha("tasksel", "tasksel/first", "multiselect", "standard, " + TAREFAS[ed]),
          _linha("d-i", "pkgsel/include", "string", " ".join(pacotes)),
          _linha("d-i", "pkgsel/upgrade", "select", "full-upgrade"),
          _linha("popularity-contest", "popularity-contest/participate", "boolean", "false"),
          _linha("d-i", "apt-setup/cdrom/set-first", "boolean", "false")]
    if repo_apt:
        L += ["# Repositorio da Estacao Beta com o pacote estacao-beta-firstboot (beta-firstboot, unidade systemd,",
              "# esquema, catalogo e politicas). O pacote ainda nao existe %s; a chave do repositorio vai em" % NAO_VERIFICADO,
              "# apt-setup/local0/key, que nao e gerada aqui.",
              _linha("d-i", "apt-setup/local0/repository", "string", "deb " + repo_apt)]
    else:
        L.append("# sem --repo-apt: o pacote estacao-beta-firstboot nao e instalado; sem ele o manifesto fica gravado e nada o aplica")
    L += ["",
          "### Carregador e fim",
          _linha("d-i", "grub-installer/only_debian", "boolean", "true"),
          _linha("d-i", "grub-installer/bootdev", "string", disco or "default"),
          _linha("d-i", "finish-install/reboot_in_progress", "note"),
          "",
          "### Entrega do manifesto: in-target roda no sistema instalado (coreutils completo).",
          "# O manifesto vai com os bytes originais; o selo sha256 e do arquivo inteiro (ver beta-firstboot).",
          "# O comando abaixo e a unica linha comprida; o preseed aceita continuacao com barra invertida.",
          _linha("d-i", "preseed/late_command", "string",
                 "in-target install -d -m 0755 /etc/estacao-beta ; \\\n"
                 "  in-target sh -c 'echo %s | base64 -d > /etc/estacao-beta/instalacao.json' ; \\\n"
                 "  in-target sh -c 'echo %s  instalacao.json > /etc/estacao-beta/instalacao.sha256' ; \\\n"
                 "  in-target chmod 0644 /etc/estacao-beta/instalacao.json /etc/estacao-beta/instalacao.sha256" % (b64, selo))]
    return "\n".join(L) + "\n"


def chaves_oficiais():
    """{chave: (dono, {tipos})} do arquivo preseed-chaves-debian13.txt."""
    saida = {}
    for linha in CHAVES.read_text(encoding="utf-8").splitlines():
        if not linha or linha.startswith("#"):
            continue
        dono, chave, tipos = linha.split()
        saida[chave] = (dono, set(tipos.split("|")))
    return saida


def linhas_de_chave(texto):
    """Itens (dono, chave, tipo, valor) do preseed; junta as continuacoes com barra invertida."""
    juntas, atual = [], ""
    for bruta in texto.splitlines():
        if atual:
            atual += bruta.strip()
        else:
            atual = bruta
        if atual.endswith("\\"):
            atual = atual[:-1].rstrip() + " "
            continue
        juntas.append(atual)
        atual = ""
    itens = []
    for l in juntas:
        if not l.strip() or l.startswith("#"):
            continue
        partes = l.split(None, 3)
        if len(partes) < 3:
            raise ErroPreseed("linha de preseed malformada: %r" % l[:60])
        itens.append((partes[0], partes[1], partes[2], partes[3] if len(partes) > 3 else ""))
    return itens


def main(argv=None):
    ap = argparse.ArgumentParser(description="Preseed do Debian 13 a partir do manifesto beta.instalacao/v1.")
    ap.add_argument("manifesto")
    ap.add_argument("--saida")
    ap.add_argument("--disco")
    ap.add_argument("--hostname")
    ap.add_argument("--dominio")
    ap.add_argument("--espelho", default="deb.debian.org")
    ap.add_argument("--repo-apt")
    ap.add_argument("--ti-usuario")
    ap.add_argument("--ti-senha-crypt-env", help="nome da variavel de ambiente com o hash crypt(3) da senha")
    a = ap.parse_args(argv)
    senha = os.environ.get(a.ti_senha_crypt_env) if a.ti_senha_crypt_env else None
    try:
        texto = gerar(Path(a.manifesto).read_bytes(), a.disco, a.hostname, a.dominio, a.espelho, a.repo_apt, a.ti_usuario, senha)
    except (ErroPreseed, ValueError, KeyError) as e:
        print("preseed: %s" % e, file=sys.stderr)
        return 1
    if a.saida:
        Path(a.saida).write_text(texto, encoding="utf-8")
        os.chmod(a.saida, 0o600 if a.ti_usuario else 0o644)
    else:
        sys.stdout.write(texto)
    return 0


if __name__ == "__main__":
    sys.exit(main())
