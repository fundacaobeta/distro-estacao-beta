#!/usr/bin/env python3
"""Renderizador de identidade da estacao (T5 de identidade/identidade-na-estacao).

Entrada: bloco `identidade` do tenant composto mais as secretarias.
Saida (caminhos relativos, mesmos bytes para a mesma entrada):

    etc/sssd/sssd.conf                  modo 0600
    etc/krb5.conf
    etc/sudoers.d/beta                  modo 0440
    usr/share/pam-configs/beta-mkhomedir      home no primeiro login, 0700 (T9)
    etc/beta/identidade.json            copia do bloco, sem segredo
    etc/beta/perfis-por-grupo.tsv       grupo sec-* -> secretaria -> perfil (T7)
    modos.json                          modo de cada arquivo (o instalador aplica)

Correcoes validadas no laboratorio de 17/12 (alicerce/identidade/laboratorio-ad/ESTUDO.md):
sem `config_file_version` (o SSSD 2.10 recusa na secao [sssd]), pam-config em /usr/share/pam-configs/
(o pam-auth-update nao le /etc/pam-configs/), `sudo_provider = none` e o responder `ifp` (sssctl domain-status).
O `memcache_size_*` fica no padrao do SSSD ate decisao do dono (identidade/identidade-na-estacao, T20).

Uso: `renderizar.py --tenant DIR --saida DIR --so identidade`. Sem relogio, sem ambiente, sem segredo.
"""
from __future__ import annotations

import json
import re

from comum import Contexto, ErroRender

# Papéis do contrato (identidade/servidor-de-identidade, plano §3). O renderizador não inventa papel.
PAPEIS_BETA = ("beta-admin-tenant", "beta-auditor", "beta-estagiario", "beta-gestor", "beta-servidor", "beta-suporte", "beta-ti")
PAPEIS_SUDO = ("beta-suporte", "beta-ti")  # R5: só estes dois
PROVEDORES_AD = {"ucs", "samba-ad", "ad-existente"}
RE_GRUPO = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")


def _grupos_org(ident: dict) -> list[str]:
    return sorted({g for g in (ident.get("mfa") or {}).get("exigir_para", []) if g.startswith("org-")})


def _nativos(ident: dict) -> dict[str, list[str]]:
    mapa = ident.get("mapeamento_grupos") or {}
    for papel, nativos in mapa.items():
        if papel not in PAPEIS_BETA and not papel.startswith("org-"):
            raise ErroRender(f"identidade.mapeamento_grupos: {papel!r} não é papel beta-* nem org-*")
        for n in nativos:
            if not RE_GRUPO.match(n):
                raise ErroRender(f"identidade.mapeamento_grupos: nome de grupo nativo inválido: {n!r}")
    return {p: sorted(set(v)) for p, v in sorted(mapa.items())}


def _sudo_nome(g: str) -> str:
    return g.replace("\\", "\\\\").replace(" ", "\\ ")


def _sssd(ident: dict) -> str:
    maq = ident["maquina"]
    if maq["provedor"] not in PROVEDORES_AD:
        raise ErroRender(f"provedor {maq['provedor']!r} ainda não tem renderizador de estação (só {sorted(PROVEDORES_AD)})")
    dias = maq.get("cache_offline_dias", ident.get("cache_offline_dias"))
    if not isinstance(dias, int) or dias < 0:
        raise ErroRender("identidade.cache_offline_dias deve ser inteiro >= 0")
    nativos = _nativos(ident)
    # L4: só entra quem pertence a um papel do tenant (beta-*, org-* ou grupo nativo mapeado para um papel).
    permitidos = sorted(set(PAPEIS_BETA) | set(_grupos_org(ident)) | {n for v in nativos.values() for n in v})
    dominio, reino = maq["dominio"], maq["kerberos_realm"]
    linhas = [
        "# Gerado por config/renderizadores/identidade.py a partir do bloco identidade do tenant. Não edite à mão.",
        "[sssd]",
        "services = nss, pam, ifp",
        f"domains = {dominio}",
        "",
        "[nss]",
        "memcache_timeout = 300",
        "",
        "[pam]",
        "offline_credentials_expiration = %d" % dias,
        "",
        f"[domain/{dominio}]",
        "id_provider = ad",
        "auth_provider = ad",
        "chpass_provider = ad",
        "sudo_provider = none",
        "access_provider = simple",
        "simple_allow_groups = " + ", ".join(permitidos),
        f"ad_domain = {dominio}",
        f"krb5_realm = {reino}",
        "realmd_tags = manages-system joined-with-adcli",
        "cache_credentials = True",
        "krb5_store_password_if_offline = True",
        "ldap_id_mapping = True",
        "use_fully_qualified_names = False",
        "fallback_homedir = /home/%u",
        "default_shell = /bin/bash",
        "enumerate = False",
        "ad_gpo_access_control = disabled",
        "",
    ]
    return "\n".join(linhas)


def _krb5(ident: dict) -> str:
    maq = ident["maquina"]
    dominio, reino = maq["dominio"], maq["kerberos_realm"]
    return "\n".join([
        "# Gerado por config/renderizadores/identidade.py. KDC por SRV (dns_lookup_kdc), sem nome de servidor fixo.",
        "[libdefaults]",
        f"    default_realm = {reino}",
        "    dns_lookup_realm = false",
        "    dns_lookup_kdc = true",
        "    rdns = false",
        "    forwardable = true",
        "    default_ccache_name = FILE:/tmp/krb5cc_%{uid}",
        "",
        "[domain_realm]",
        f"    .{dominio} = {reino}",
        f"    {dominio} = {reino}",
        "",
    ])


def _sudoers(ident: dict) -> str:
    nativos = _nativos(ident)
    linhas = [
        "# Gerado por config/renderizadores/identidade.py. Só beta-ti e beta-suporte têm sudo (R5).",
        "Defaults use_pty",
        'Defaults logfile="/var/log/sudo-beta.log"',
        "Defaults syslog=authpriv",
    ]
    for papel in sorted(PAPEIS_SUDO):
        for g in [papel] + nativos.get(papel, []):
            linhas.append(f"%{_sudo_nome(g)} ALL=(ALL:ALL) ALL")
    return "\n".join(linhas) + "\n"


def _pam_mkhomedir() -> str:
    return "\n".join([
        "Name: Beta: cria o home no primeiro login (0700)",
        "Default: yes",
        "Priority: 0",
        "Session-Type: Additional",
        "Session:",
        "\trequired\t\t\tpam_mkhomedir.so umask=0077 skel=/etc/skel",
        "",
    ])


def _perfis(ctx: Contexto) -> str:
    linhas = []
    for slug, doc in sorted(ctx.comp.secretarias.items()):
        grupo = (doc.get("grupos") or [None])[0]
        if grupo:
            linhas.append(f"{grupo}\t{slug}\t{doc.get('perfil')}")
    return "\n".join(linhas) + "\n"


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    ident = ctx.orgao.get("identidade")
    if not ident or "maquina" not in ident:
        raise ErroRender("o tenant não tem o bloco identidade.maquina")
    saida = {
        "etc/sssd/sssd.conf": _sssd(ident),
        "etc/krb5.conf": _krb5(ident),
        "etc/sudoers.d/beta": _sudoers(ident),
        "usr/share/pam-configs/beta-mkhomedir": _pam_mkhomedir(),
        "etc/beta/identidade.json": json.dumps(
            {k: ident[k] for k in sorted(ident) if k in ("contrato", "realm", "maquina", "mapeamento_grupos", "cache_offline_dias")},
            ensure_ascii=False, sort_keys=True, indent=2) + "\n",
        "etc/beta/perfis-por-grupo.tsv": _perfis(ctx),
        "modos.json": json.dumps({"etc/sssd/sssd.conf": "0600", "etc/sudoers.d/beta": "0440"}, indent=2, sort_keys=True) + "\n",
    }
    return {k: v.encode("utf-8") for k, v in saida.items()}
