#!/usr/bin/env python3
"""Deriva o realm de laboratório do Workspace a partir do realm renderizado por config/renderizadores.

Uso: preparar-realm.py REALM_RENDERIZADO.json SAIDA.json
Segredos e senhas vêm do ambiente (gerados por lib/gerar-env.sh). Nada é gravado no repositório.
Mantém: clientes e mapeadores renderizados, grupos e papéis. Remove: federação LDAP (components) e
provedores externos (gov.br, Entra), que não existem no laboratório. Acrescenta: cliente do Stalwart,
cliente do Jitsi (com fluxo que só deixa o grupo beta-gestor entrar) e três usuários de teste.
Não mexe no redirect do Nextcloud nem em `bruteForceProtected`: vêm do renderizador. Se o redirect renderizado
não for o do `user_oidc` neste laboratório, o script falha (o tenant de laboratório tem domínio teste.beta.test).
"""
import json, os, sys

URL_NC = os.environ.get("NC_URL", "https://nextcloud.teste.beta.test")
DOMINIO = os.environ.get("MAIL_DOMAIN", "teste.beta.test")
JITSI_URL = os.environ.get("JITSI_URL", "https://jitsi.teste.beta.test")
PAPEL_JITSI = "beta-gestor"
FLUXO_JITSI_ID = "6f1d3b52-7c0e-4f64-9a1e-5b7d0c1a2e01"   # id fixo: a importação nativa liga o fluxo ao cliente por id

ESCOPOS_STALWART = [
    "urn:ietf:params:oauth:scope:mail",
    "urn:ietf:params:oauth:scope:calendars",
    "urn:ietf:params:oauth:scope:contacts",
    "urn:ietf:params:oauth:scope:files",
]


def mapeador_aud(nome, aud):
    return {"name": nome, "protocol": "openid-connect", "protocolMapper": "oidc-audience-mapper",
            "config": {"included.custom.audience": aud, "id.token.claim": "false",
                       "access.token.claim": "true", "introspection.token.claim": "true"}}


def main():
    ent, sai = sys.argv[1], sys.argv[2]
    r = json.load(open(ent))
    r.pop("components", None)
    r["identityProviders"] = []
    r["identityProviderMappers"] = []
    r["sslRequired"] = "none"          # laboratório em HTTP dentro da rede do contêiner
    r["registrationAllowed"] = False
    # bruteForceProtected e failureFactor ficam como o renderizador gerou (decisão 2: o bloqueio por conta é do Keycloak)
    assert r.get("bruteForceProtected") is True, "o realm renderizado deve ter bruteForceProtected"
    r["passwordPolicy"] = ""
    # o fluxo de browser renderizado pode exigir MFA ou provedor: laboratório usa o padrão
    for k in ("authenticationFlows", "authenticatorConfig", "browserFlow"):
        r.pop(k, None)

    # escopos de cliente com os nomes que o Stalwart exige no token
    r["clientScopes"] = [
        {"name": n, "protocol": "openid-connect",
         "attributes": {"include.in.token.scope": "true", "display.on.consent.screen": "false"}}
        for n in ESCOPOS_STALWART
    ]

    # o import com clientScopes próprio substitui os padrões do Keycloak: recria o mínimo (sub, nome, e-mail)
    def m(nome, tipo, **cfg):
        base = {"id.token.claim": "true", "access.token.claim": "true", "userinfo.token.claim": "true"}
        base.update(cfg)
        return {"name": nome, "protocol": "openid-connect", "protocolMapper": tipo, "config": base}
    padrao = lambda n, ms: {"name": n, "protocol": "openid-connect",
                            "attributes": {"include.in.token.scope": "true", "display.on.consent.screen": "false"},
                            "protocolMappers": ms}
    r["clientScopes"] += [
        padrao("basic", [m("sub", "oidc-sub-mapper")]),
        padrao("profile", [
            m("username", "oidc-usermodel-attribute-mapper", **{"user.attribute": "username", "claim.name": "preferred_username", "jsonType.label": "String"}),
            m("given name", "oidc-usermodel-attribute-mapper", **{"user.attribute": "firstName", "claim.name": "given_name", "jsonType.label": "String"}),
            m("family name", "oidc-usermodel-attribute-mapper", **{"user.attribute": "lastName", "claim.name": "family_name", "jsonType.label": "String"}),
            m("full name", "oidc-full-name-mapper")]),
        padrao("email", [
            m("email", "oidc-usermodel-attribute-mapper", **{"user.attribute": "email", "claim.name": "email", "jsonType.label": "String"}),
            m("email verified", "oidc-usermodel-property-mapper", **{"user.attribute": "emailVerified", "claim.name": "email_verified", "jsonType.label": "boolean"})]),
    ]
    r["defaultDefaultClientScopes"] = ["basic", "profile", "email"]
    r["defaultOptionalClientScopes"] = []

    clientes = {c["clientId"]: c for c in r["clients"]}
    nc = clientes["app-nextcloud"]
    nc["secret"] = os.environ["BETA_CLIENTE_APP_NEXTCLOUD_SECRET"]
    # Sem derivação manual: o redirect renderizado já tem de ser o do user_oidc, no host do tenant de laboratório.
    assert nc["redirectUris"] == [f"{URL_NC}/apps/user_oidc/code"], nc["redirectUris"]
    assert nc["rootUrl"] == URL_NC, nc["rootUrl"]
    # mantém só o cliente do Nextcloud entre os renderizados; os demais são de outros serviços
    r["clients"] = [nc]

    r["clients"].append({
        "clientId": "app-stalwart", "name": "Stalwart (clientes de e-mail, agenda e contatos)",
        "enabled": True, "protocol": "openid-connect", "publicClient": True,
        "standardFlowEnabled": True, "directAccessGrantsEnabled": True,  # direct grant só no laboratório
        "redirectUris": ["http://beta-workspace-stalwart:8080/*"],
        "attributes": {"pkce.code.challenge.method": "S256"},
        "defaultClientScopes": ["basic", "profile", "email"] + ESCOPOS_STALWART,
        "protocolMappers": [mapeador_aud("aud-stalwart", "app-stalwart")],
    })
    r["clients"].append({
        "clientId": "app-artcraft", "name": "ArtCraft na estação (WebDAV do Nextcloud com token OIDC)",
        "enabled": True, "protocol": "openid-connect", "publicClient": True,
        "standardFlowEnabled": True, "directAccessGrantsEnabled": True,
        "redirectUris": ["http://127.0.0.1/*"],
        "attributes": {"pkce.code.challenge.method": "S256"},
        "defaultClientScopes": ["basic", "profile", "email"],
        "protocolMappers": [mapeador_aud("aud-nextcloud", "app-nextcloud")],
    })
    # Jitsi: o adaptador OIDC (jitsi-contrib/jitsi-oidc-adapter) faz o login do navegador no Keycloak e assina o
    # JWT da sala (HS256, `room` = sala do pedido). O cliente é público (PKCE não se aplica: o adaptador usa o
    # fluxo de código sem segredo). Só quem tem o papel beta-gestor passa: fluxo de navegador próprio do cliente.
    r["clients"].append({
        "clientId": "app-jitsi", "name": "Jitsi Meet (adaptador OIDC)",
        "enabled": True, "protocol": "openid-connect", "publicClient": True,
        "standardFlowEnabled": True, "directAccessGrantsEnabled": False,
        "redirectUris": [f"{JITSI_URL}/oidc/tokenize"],
        "webOrigins": [JITSI_URL],
        "attributes": {},
        "defaultClientScopes": ["basic", "profile", "email"],
        "authenticationFlowBindingOverrides": {"browser": FLUXO_JITSI_ID},
    })
    flows = r.setdefault("authenticationFlows", [])
    def ex(req, prio, auth=None, flow=None, cfg=None):
        e = {"requirement": req, "priority": prio, "userSetupAllowed": False, "autheticatorFlow": flow is not None}
        if flow: e["flowAlias"] = flow
        else: e["authenticator"] = auth
        if cfg: e["authenticatorConfig"] = cfg
        return e
    def fl(alias, execs, topo=False, fid=None):
        d = {"alias": alias, "description": "", "providerId": "basic-flow", "topLevel": topo, "builtIn": False,
             "authenticationExecutions": execs}
        if fid: d["id"] = fid
        return d
    flows += [
        fl("beta-jitsi-grupo", [ex("REQUIRED", 10, flow="beta-jitsi-autenticar"), ex("CONDITIONAL", 20, flow="beta-jitsi-negar")], True, FLUXO_JITSI_ID),
        fl("beta-jitsi-autenticar", [ex("ALTERNATIVE", 10, "auth-cookie"), ex("ALTERNATIVE", 20, flow="beta-jitsi-formulario")]),
        fl("beta-jitsi-formulario", [ex("REQUIRED", 10, "auth-username-password-form")]),
        fl("beta-jitsi-negar", [ex("REQUIRED", 10, "conditional-user-role", cfg="beta-jitsi-condicao"),
                                ex("REQUIRED", 20, "deny-access-authenticator", cfg="beta-jitsi-mensagem")]),
    ]
    r.setdefault("authenticatorConfig", []).extend([
        {"alias": "beta-jitsi-condicao", "config": {"condUserRole": PAPEL_JITSI, "negate": "true"}},
        {"alias": "beta-jitsi-mensagem", "config": {"denyErrorMessage": "Sem permissão para criar salas"}},
    ])
    # o grupo beta-gestor carrega o papel de mesmo nome (o renderizador cria o grupo e o papel, mas não os liga)
    for g in r["groups"]:
        if g["name"] == "beta-gestor":
            g["realmRoles"] = sorted(set(g.get("realmRoles", [])) | {PAPEL_JITSI})

    usuarios = []
    # ana: servidora e gestora (cria sala). bruno: servidor, fora do grupo. carla: conta da prova de senha velha.
    for nome, sobrenome, grupos in (("ana", "Teste", ["/beta-servidor", "/beta-gestor"]), ("bruno", "Teste", ["/beta-servidor"]),
                                    ("carla", "Teste", ["/beta-servidor"])):
        usuarios.append({
            "username": nome, "enabled": True, "emailVerified": True,
            "firstName": nome.capitalize(), "lastName": sobrenome,
            "email": f"{nome}@{DOMINIO}",
            "groups": grupos,
            "credentials": [{"type": "password", "temporary": False,
                             "value": os.environ["BETA_LAB_SENHA_USUARIOS"]}],
        })
    r["users"] = usuarios
    json.dump(r, open(sai, "w"), indent=2, ensure_ascii=False)
    print(f"realm {r['realm']}: clientes {[c['clientId'] for c in r['clients']]}, usuários {[u['username'] for u in usuarios]}")


main()
