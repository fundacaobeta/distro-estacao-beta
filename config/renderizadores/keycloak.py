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
        "redirectUris": [f"https://{host}{CALLBACK}"],
        "webOrigins": [f"https://{host}"],
        "attributes": {
            "pkce.code.challenge.method": "S256",
            "post.logout.redirect.uris": f"https://{host}/",
        },
        "protocolMappers": _mapeadores(realm),
    }


def _dn(dominio: str) -> str:
    return ",".join(f"DC={p}" for p in dominio.split("."))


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
            base = _dn(maq["dominio"])
            componentes.setdefault("org.keycloak.storage.UserStorageProvider", []).append({
                "name": "diretorio-do-orgao",
                "providerId": "ldap",
                "config": {
                    "vendor": ["ad"],
                    "connectionUrl": [f"ldaps://{maq['dominio']}:636"],
                    "usersDn": [f"CN=Users,{base}"],
                    "bindDn": [env("ldap", "bind_dn")],
                    "bindCredential": [env("ldap", "bind_credencial")],
                    "authType": ["simple"],
                    "useTruststoreSpi": ["ldapsOnly"],
                    "startTls": ["false"],
                    "editMode": ["READ_ONLY"],
                    "usernameLDAPAttribute": ["sAMAccountName"],
                    "rdnLDAPAttribute": ["cn"],
                    "uuidLDAPAttribute": ["objectGUID"],
                    "userObjectClasses": ["person, organizationalPerson, user"],
                    "enabled": ["true"],
                    "importEnabled": ["true"],
                },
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
        "groups": [{"name": g} for g in sorted(grupos)],
        "clients": clientes,
        "identityProviders": idps,
        "identityProviderMappers": mapeadores,
    }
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
