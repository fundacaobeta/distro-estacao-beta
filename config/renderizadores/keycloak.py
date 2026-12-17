"""Realm do Keycloak e clientes OIDC por tenant, no formato do keycloak-config-cli.

O keycloak-config-cli importa um RealmRepresentation (JSON ou YAML) e troca `$(env:VAR)` por
variavel de ambiente na hora de aplicar. Por isso o arquivo gerado NUNCA traz segredo: so
`$(env:BETA_...)`, e o pipeline do tenant injeta os valores decifrados do SOPS.

Contrato de identidade: docs/specs/identidade/servidor-de-identidade (plan.md 3.1 a 3.5).
O teste valida cada chave do JSON contra as representacoes da API REST oficial do Keycloak
(`keycloak/representacoes.json`, extraido da documentacao oficial).
"""
from __future__ import annotations

import json
import re
from pathlib import Path

from comum import AQUI, Contexto, ErroRender, json_bytes

PAPEIS_BETA = ["beta-servidor", "beta-gestor", "beta-ti", "beta-estagiario",
               "beta-admin-tenant", "beta-suporte", "beta-auditor"]
CLIENTES_PADRAO = {"beta-portal": "portal", "beta-painel": "painel", "beta-control": "control"}
CALLBACK = "/oauth2/callback"
# Caminho de retorno por cliente. O padrao e o do oauth2-proxy. O app `user_oidc` do Nextcloud tem o proprio
# (lab. do Workspace, 17/12/2026: com `/oauth2/callback` o login do Nextcloud nao completa).
CALLBACKS = {"app-nextcloud": "/apps/user_oidc/code"}


def variavel(*partes: str) -> str:
    """Nome de variavel de ambiente: BETA_<PARTES>, so A-Z, 0-9 e _."""
    return "BETA_" + re.sub(r"[^A-Z0-9]+", "_", "_".join(partes).upper()).strip("_")


def env(*partes: str) -> str:
    return f"$(env:{variavel(*partes)})"


def _mapeadores(realm: str) -> list[dict]:
    def m(nome, tipo, **cfg):
        base = {"id.token.claim": "true", "access.token.claim": "true", "userinfo.token.claim": "true"}
        base.update(cfg)
        return {"name": nome, "protocol": "openid-connect", "protocolMapper": tipo, "config": base}
    return [
        m("beta_tenant", "oidc-hardcoded-claim-mapper", **{"claim.name": "beta_tenant", "claim.value": realm, "jsonType.label": "String"}),
        m("beta_secretaria", "oidc-usermodel-attribute-mapper", **{"user.attribute": "beta_secretaria", "claim.name": "beta_secretaria", "jsonType.label": "String"}),
        m("groups", "oidc-group-membership-mapper", **{"claim.name": "groups", "full.path": "false"}),
    ]


def _cliente(cid: str, host: str, nome: str, realm: str) -> dict:
    return {
        "clientId": cid,
        "name": nome,
        "enabled": True,
        "protocol": "openid-connect",
        "publicClient": False,
        "secret": env("cliente", cid, "secret"),
        "standardFlowEnabled": True,
        "implicitFlowEnabled": False,
        "directAccessGrantsEnabled": False,
        "serviceAccountsEnabled": False,
        "rootUrl": f"https://{host}",
        "baseUrl": "/",
        "redirectUris": [f"https://{host}{CALLBACKS.get(cid, CALLBACK)}"],
        "webOrigins": [f"https://{host}"],
        "attributes": {
            "pkce.code.challenge.method": "S256",
            "post.logout.redirect.uris": f"https://{host}/",
        },
        "protocolMappers": _mapeadores(realm),
    }


def _dn(dominio: str) -> str:
    return ",".join(f"DC={p}" for p in dominio.split("."))


# Como cada tipo de diretorio expoe usuarios e grupos ao Keycloak. A chave e `identidade.maquina.provedor`.
#  - AD (Active Directory, Samba AD, UCS com Samba 4): usuario `sAMAccountName`, grupo `group` com `member` (DN).
#  - LDAP POSIX (OpenLDAP e GLAuth): usuario `uid`, grupo `groupOfUniqueNames` com `uniqueMember` (DN), como o
#    laboratorio de alicerce/infra provou com o GLAuth. `uuid` fica em `uid` porque o GLAuth nao publica entryUUID.
# freeipa nao tem perfil: levanta erro em vez de gerar um realm que nao importa usuario.
_AD = {
    "vendor": "ad", "usuario": "sAMAccountName", "rdn": "cn", "uuid": "objectGUID",
    "classes_usuario": "person, organizationalPerson, user", "classes_grupo": "group",
    "membro": "member", "membro_tipo": "DN", "usuarios_dn": "CN=Users,{base}", "grupos_dn": "{base}",
}
_POSIX = {
    "vendor": "other", "usuario": "uid", "rdn": "uid", "uuid": "uid",
    "classes_usuario": "posixAccount", "classes_grupo": "groupOfUniqueNames",
    "membro": "uniqueMember", "membro_tipo": "DN", "usuarios_dn": "{base}", "grupos_dn": "ou=groups,{base}",
}
PERFIS_DIRETORIO = {"ucs": _AD, "samba-ad": _AD, "ad-existente": _AD, "openldap": _POSIX}
RE_GRUPO_NATIVO = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")


def _perfil_diretorio(provedor: str) -> dict:
    p = PERFIS_DIRETORIO.get(provedor)
    if p is None:
        raise ErroRender(f"identidade.maquina.provedor: {provedor!r} sem perfil de federacao LDAP no Keycloak "
                         f"(validos: {', '.join(sorted(PERFIS_DIRETORIO))})")
    return p


def grupos_nativos(ident: dict) -> dict[str, list[str]]:
    """`mapeamento_grupos` validado: papel/grupo Beta -> nomes de grupo do diretorio.

    O nome entra no filtro LDAP do mapper de grupos; so se aceitam letras, digitos, `.`, `_` e `-`,
    o que torna impossivel injetar `(`, `)`, `*` ou `\\` no filtro.
    """
    saida: dict[str, list[str]] = {}
    for beta, nativos in sorted((ident.get("mapeamento_grupos") or {}).items()):
        for n in nativos:
            if not RE_GRUPO_NATIVO.match(n):
                raise ErroRender(f"identidade.mapeamento_grupos: nome de grupo nativo invalido: {n!r}")
        saida[beta] = sorted(set(nativos))
    return saida


def _mapeador_atributo(nome: str, modelo: str, ldap: str) -> dict:
    return {"name": nome, "providerId": "user-attribute-ldap-mapper", "config": {
        "user.model.attribute": [modelo], "ldap.attribute": [ldap], "read.only": ["true"],
        "always.read.value.from.ldap": ["true"], "is.mandatory.in.ldap": ["false"]}}


def _mapeador_username(ldap: str) -> dict:
    """Obrigatorio: sem ele o usuario importado fica sem `username`. `sAMAccountName` no AD, `uid` no LDAP POSIX."""
    return {"name": "username", "providerId": "user-attribute-ldap-mapper", "config": {
        "user.model.attribute": ["username"], "ldap.attribute": [ldap], "read.only": ["true"],
        "always.read.value.from.ldap": ["false"], "is.mandatory.in.ldap": ["true"]}}


def _provedores(o: dict, realm: str) -> tuple[list[dict], dict, list[dict]]:
    ident = o["identidade"]
    maq = ident["maquina"]
    ap = ident["aplicacao"]
    idps: list[dict] = []
    componentes: dict[str, list[dict]] = {}
    mapeadores: list[dict] = []
    for p in ap.get("provedores", []):
        tipo = p["tipo"]
        if tipo == "ldap":
            pf = _perfil_diretorio(maq["provedor"])
            base = _dn(maq["dominio"]) if pf is _AD else ",".join(f"dc={x}" for x in maq["dominio"].split("."))
            nativos = sorted({n for v in grupos_nativos(ident).values() for n in v})
            filtro = "".join(f"(cn={c})" for c in ["beta-*", "sec-*", "org-*", *nativos])
            componentes.setdefault("org.keycloak.storage.UserStorageProvider", []).append({
                "name": "diretorio-do-orgao",
                "providerId": "ldap",
                "config": {
                    "vendor": [pf["vendor"]],
                    "connectionUrl": [f"ldaps://{maq['dominio']}:636"],
                    "usersDn": [pf["usuarios_dn"].format(base=base)],
                    "bindDn": [env("ldap", "bind_dn")],
                    "bindCredential": [env("ldap", "bind_credencial")],
                    "authType": ["simple"],
                    "useTruststoreSpi": ["ldapsOnly"],
                    "startTls": ["false"],
                    "editMode": ["READ_ONLY"],
                    "usernameLDAPAttribute": [pf["usuario"]],
                    "rdnLDAPAttribute": [pf["rdn"]],
                    "uuidLDAPAttribute": [pf["uuid"]],
                    "userObjectClasses": [pf["classes_usuario"]],
                    "enabled": ["true"],
                    "importEnabled": ["true"],
                },
                # O import (keycloak-config-cli) NAO roda o onCreate do provedor LDAP, que no console e na API
                # REST cria os mapeadores padrao. Sem o de `username` o Keycloak nao pede o atributo ao
                # diretorio e recusa todo usuario ("User returned from LDAP has null username"; laboratorio
                # de 17/12: 14 de 14 falhas). Por isso username, e-mail e nome saem aqui, por tipo de diretorio.
                # Grupos: so os do contrato (beta-*, sec-*, org-*) e os nativos de `mapeamento_grupos`.
                # O papel Beta dos nativos vem do grupo do realm de mesmo nome (ver `realm()`).
                "subComponents": {"org.keycloak.storage.ldap.mappers.LDAPStorageMapper": [
                    _mapeador_username(pf["usuario"]),
                    _mapeador_atributo("email", "email", "mail"),
                    _mapeador_atributo("first name", "firstName", "givenName"),
                    _mapeador_atributo("last name", "lastName", "sn"),
                    {
                        "name": "grupos",
                        "providerId": "group-ldap-mapper",
                        "config": {
                            "groups.dn": [pf["grupos_dn"].format(base=base)],
                            "group.name.ldap.attribute": ["cn"],
                            "group.object.classes": [pf["classes_grupo"]],
                            "preserve.group.inheritance": ["false"],
                            "ignore.missing.groups": ["true"],
                            "membership.ldap.attribute": [pf["membro"]],
                            "membership.attribute.type": [pf["membro_tipo"]],
                            "membership.user.ldap.attribute": [pf["usuario"]],
                            "groups.ldap.filter": [f"(|{filtro})"],
                            "mode": ["READ_ONLY"],
                            "user.roles.retrieve.strategy": ["LOAD_GROUPS_BY_MEMBER_ATTRIBUTE"],
                            "memberof.ldap.attribute": ["memberOf"],
                            "mapped.group.attributes": [""],
                            "drop.non.existing.groups.during.sync": ["false"],
                            "groups.path": ["/"],
                        },
                    },
                ]},
            })
        elif tipo == "entra":
            t = p["tenant_id"]
            idps.append({
                "alias": "entra", "displayName": "Microsoft Entra ID", "providerId": "oidc", "enabled": True,
                "trustEmail": False, "storeToken": False, "firstBrokerLoginFlowAlias": "first broker login",
                "config": {
                    "issuer": f"https://login.microsoftonline.com/{t}/v2.0",
                    "authorizationUrl": f"https://login.microsoftonline.com/{t}/oauth2/v2.0/authorize",
                    "tokenUrl": f"https://login.microsoftonline.com/{t}/oauth2/v2.0/token",
                    "jwksUrl": f"https://login.microsoftonline.com/{t}/discovery/v2.0/keys",
                    "validateSignature": "true", "useJwksUrl": "true", "pkceEnabled": "true", "pkceMethod": "S256",
                    "defaultScope": "openid profile email",
                    "clientId": env("entra", "client_id"), "clientSecret": env("entra", "client_secret"),
                },
            })
        elif tipo == "google":
            idps.append({
                "alias": "google", "displayName": "Google", "providerId": "google", "enabled": True,
                "trustEmail": False, "storeToken": False, "firstBrokerLoginFlowAlias": "first broker login",
                "config": {"clientId": env("google", "client_id"),
                           "clientSecret": env("google", "client_secret"), "defaultScope": "openid profile email"},
            })
        else:  # o esquema ja restringe; defesa contra tipo novo sem renderizador
            raise ErroRender(f"identidade.aplicacao.provedores: tipo {tipo!r} sem renderizador")
    if (ap.get("govbr") or {}).get("habilitar"):
        idps.append({
            "alias": "govbr", "displayName": "gov.br", "providerId": "oidc", "enabled": True,
            "trustEmail": False, "storeToken": False, "firstBrokerLoginFlowAlias": "first broker login",
            "config": {
                "issuer": "https://sso.acesso.gov.br", "authorizationUrl": "https://sso.acesso.gov.br/authorize",
                "tokenUrl": "https://sso.acesso.gov.br/token", "jwksUrl": "https://sso.acesso.gov.br/jwk",
                "validateSignature": "true", "useJwksUrl": "true", "pkceEnabled": "true", "pkceMethod": "S256",
                "defaultScope": "openid email profile",
                "clientId": env("govbr", "client_id"), "clientSecret": env("govbr", "client_secret"),
            },
        })
    # grupos nativos -> grupos Beta, para IdPs OIDC de nuvem
    for beta, nativos in sorted((ident.get("mapeamento_grupos") or {}).items()):
        for idp in idps:
            if idp["alias"] in ("entra", "google"):
                for nativo in nativos:
                    mapeadores.append({
                        "name": f"{idp['alias']}-{beta}-{re.sub('[^a-z0-9]+', '-', nativo.lower())}",
                        "identityProviderAlias": idp["alias"],
                        "identityProviderMapper": "oidc-advanced-group-idp-mapper",
                        "config": {"claims": json.dumps([{"key": "groups", "value": nativo}]),
                                   "are.claim.values.regex": "false", "group": f"/{beta}", "syncMode": "FORCE"},
                    })
    return idps, componentes, mapeadores


PAPEL_MFA = "beta-mfa-obrigatorio"
FLUXO_NAVEGADOR = "beta-navegador"


def _fluxo_mfa(metodos: list[str]) -> tuple[list[dict], list[dict]]:
    """Fluxo de navegador com segundo fator condicional ao papel `beta-mfa-obrigatorio`.

    Espelha o modulo OpenTofu keycloak-realm: cookie OU (senha E condicional(papel -> TOTP/WebAuthn)).
    O Keycloak nao tem condicao por grupo; os grupos de `mfa.exigir_para` recebem o papel.
    """
    def exe(autenticador=None, req="REQUIRED", prio=10, fluxo=None, config=None):
        e = {"requirement": req, "priority": prio, "userSetupAllowed": False, "autheticatorFlow": fluxo is not None}
        if fluxo:
            e["flowAlias"] = fluxo
        else:
            e["authenticator"] = autenticador
        if config:
            e["authenticatorConfig"] = config
        return e

    ambos = "totp" in metodos and "webauthn" in metodos
    segundo = []
    if "totp" in metodos:
        segundo.append(exe("auth-otp-form", "ALTERNATIVE" if ambos else "REQUIRED", 20))
    if "webauthn" in metodos:
        segundo.append(exe("webauthn-authenticator", "ALTERNATIVE" if ambos else "REQUIRED", 30))
    def fl(alias, execs, topo=False, desc=""):
        return {"alias": alias, "description": desc, "providerId": "basic-flow", "topLevel": topo,
                "builtIn": False, "authenticationExecutions": execs}
    fluxos = [
        fl(FLUXO_NAVEGADOR, [exe("auth-cookie", "ALTERNATIVE", 10), exe(None, "ALTERNATIVE", 20, "beta-formularios")], True,
           "Senha para todos; segundo fator para quem tem o papel " + PAPEL_MFA + "."),
        fl("beta-formularios", [exe("auth-username-password-form", "REQUIRED", 10),
                                exe(None, "CONDITIONAL", 20, "beta-segundo-fator")]),
        fl("beta-segundo-fator", [exe("conditional-user-role", "REQUIRED", 10, config="beta-mfa-obrigatorio-condicao")] + segundo),
    ]
    config = [{"alias": "beta-mfa-obrigatorio-condicao", "config": {"condUserRole": PAPEL_MFA, "negate": "false"}}]
    return fluxos, config


def _grupos_nativos_com_papel(ident: dict, ja: set[str], exigir_mfa: set[str]) -> list[dict]:
    """Grupos do diretorio do orgao (`mapeamento_grupos`) como grupos do realm com o papel Beta.

    O `group-ldap-mapper` sincroniza o grupo do diretorio pelo nome (`cn`) e reaproveita o grupo do realm
    que ja existe com esse nome, mantendo o mapeamento de papel. Quem esta em `TI-Prefeitura` passa a ter
    o papel `beta-ti` (e `beta-mfa-obrigatorio`, se `beta-ti` esta em `mfa.exigir_para`).
    Chave `org-*` nao e papel: so herda o papel de MFA.
    """
    papeis: dict[str, set[str]] = {}
    for beta, nativos in grupos_nativos(ident).items():
        for n in nativos:
            if n in ja:
                raise ErroRender(f"identidade.mapeamento_grupos: o grupo nativo {n!r} ja e um grupo Beta do realm")
            alvo = papeis.setdefault(n, set())
            if beta in PAPEIS_BETA:
                alvo.add(beta)
            if beta in exigir_mfa:
                alvo.add(PAPEL_MFA)
    return [({"name": n, "realmRoles": sorted(r)} if r else {"name": n}) for n, r in sorted(papeis.items())]


def realm(ctx: Contexto) -> dict:
    o = ctx.orgao
    ident = o["identidade"]
    nome = ident["realm"]
    dom = o["dominio"]
    sess = ident.get("sessao") or {}
    mfa = ident.get("mfa") or {}
    grupos = set(PAPEIS_BETA)
    for g in (ident.get("mapeamento_grupos") or {}):
        grupos.add(g)
    for g in mfa.get("exigir_para") or []:
        grupos.add(g)
    for s in (o.get("secretarias") or {}).values():
        if s.get("grupo"):
            grupos.add(s["grupo"])
    clientes = [_cliente(cid, f"{sub}.{dom}", cid, nome) for cid, sub in sorted(CLIENTES_PADRAO.items())]
    clientes += [_cliente(f"app-{a}", f"{a}.{dom}", f"Aplicativo {a}", nome) for a in sorted(o.get("apps") or [])]
    idps, componentes, mapeadores = _provedores(o, nome)
    webauthn = "webauthn" in (mfa.get("aplicacao") or [])
    exigir = set(mfa.get("exigir_para") or [])
    metodos = [m for m in (mfa.get("aplicacao") or []) if m in ("totp", "webauthn")]
    usa_mfa = bool(exigir and metodos)
    doc = {
        "realm": nome,
        "displayName": o.get("nome") or o["orgao"],
        "enabled": True,
        "sslRequired": "external",
        "registrationAllowed": False,
        "resetPasswordAllowed": False,
        "rememberMe": False,
        "loginWithEmailAllowed": True,
        "duplicateEmailsAllowed": False,
        "editUsernameAllowed": False,
        "bruteForceProtected": True,
        "failureFactor": 5,
        "passwordPolicy": "length(12) and notUsername",
        "ssoSessionIdleTimeout": int(sess.get("ociosa_minutos", 30)) * 60,
        "ssoSessionMaxLifespan": int(sess.get("maxima_horas", 8)) * 3600,
        "eventsEnabled": True,
        "eventsListeners": ["jboss-logging"],
        "adminEventsEnabled": True,
        "adminEventsDetailsEnabled": True,
        "internationalizationEnabled": True,
        "supportedLocales": ["pt-BR"],
        "defaultLocale": "pt-BR",
        "otpPolicyType": "totp",
        "otpPolicyAlgorithm": "HmacSHA1",
        "otpPolicyDigits": 6,
        "otpPolicyPeriod": 30,
        "webAuthnPolicyUserVerificationRequirement": "required" if webauthn else "preferred",
        "attributes": {"beta.contrato": ident["contrato"], "beta.mfa.exigir_para": ",".join(mfa.get("exigir_para") or [])},
        "roles": {"realm": [{"name": p, "description": f"Papel padrao Beta {p}"} for p in PAPEIS_BETA]},
        "groups": [({"name": g, "realmRoles": [PAPEL_MFA]} if usa_mfa and g in exigir else {"name": g})
                   for g in sorted(grupos)] + _grupos_nativos_com_papel(ident, grupos, exigir if usa_mfa else set()),
        "clients": clientes,
        "identityProviders": idps,
        "identityProviderMappers": mapeadores,
    }
    if usa_mfa:
        doc["roles"]["realm"].append({"name": PAPEL_MFA, "description": "Exige segundo fator no login (grupos de mfa.exigir_para)"})
        doc["authenticationFlows"], doc["authenticatorConfig"] = _fluxo_mfa(metodos)
        doc["browserFlow"] = FLUXO_NAVEGADOR
    if componentes:
        doc["components"] = componentes
    return doc


def variaveis_usadas(doc: dict) -> list[str]:
    """Nomes das variaveis `$(env:X)` que o pipeline precisa fornecer (sem valores)."""
    return sorted(set(re.findall(r"\$\(env:([A-Z0-9_]+)\)", json.dumps(doc))))


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    r = realm(ctx)
    return {
        f"keycloak/realm-{r['realm']}.json": json_bytes(r),
        "keycloak/variaveis-de-ambiente.json": json_bytes({"esquema": "beta.keycloak-variaveis/v1",
                                                           "variaveis": variaveis_usadas(r)}),
    }


# ---------------------------------------------------------------- validacao (usada pelo teste)

CAMINHO_REPRESENTACOES = AQUI / "keycloak" / "representacoes.json"
_TIPOS = {"string": str, "boolean": bool, "integer": int, "number": (int, float), "array": list, "object": dict}


def validar_realm(doc: dict, representacoes: dict | None = None) -> list[str]:
    """Confere nomes e tipos das propriedades contra a documentacao oficial. Devolve erros."""
    reps = representacoes or json.loads(CAMINHO_REPRESENTACOES.read_text(encoding="utf-8"))["representacoes"]
    erros: list[str] = []

    def checar(obj: dict, rep: str, caminho: str):
        props = reps[rep]
        for k, v in obj.items():
            if k not in props:
                erros.append(f"{caminho}.{k}: propriedade inexistente em {rep}")
                continue
            esperado = props[k]["tipo"]
            tipo = _TIPOS.get(esperado)
            if tipo and (not isinstance(v, tipo) or (esperado != "boolean" and isinstance(v, bool))):
                erros.append(f"{caminho}.{k}: esperado {esperado}, veio {type(v).__name__}")
                continue
            item = props[k]["item_ref"]
            if item and item in reps and isinstance(v, list):
                for i, x in enumerate(v):
                    checar(x, item, f"{caminho}.{k}[{i}]")
            elif props[k]["ref"] in reps and isinstance(v, dict):
                checar(v, props[k]["ref"], f"{caminho}.{k}")

    checar(doc, "RealmRepresentation", "realm")
    for tipo, lista in (doc.get("components") or {}).items():
        for i, c in enumerate(lista):
            checar(c, "ComponentExportRepresentation", f"components[{tipo}][{i}]")
    roles = doc.get("roles") or {}
    for i, r in enumerate(roles.get("realm") or []):
        checar(r, "RoleRepresentation", f"roles.realm[{i}]")
    return erros
