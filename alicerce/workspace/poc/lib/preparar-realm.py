#!/usr/bin/env python3
"""Deriva o realm de laboratório do Workspace a partir do realm renderizado por config/renderizadores.

Uso: preparar-realm.py REALM_RENDERIZADO.json SAIDA.json
Segredos e senhas vêm do ambiente (gerados por lib/gerar-env.sh). Nada é gravado no repositório.
Mantém: clientes e mapeadores renderizados, grupos e papéis. Remove: federação LDAP (components) e
provedores externos (gov.br, Entra), que não existem no laboratório. Acrescenta: cliente do Stalwart,
cliente do Jitsi, ajuste de redirect do Nextcloud e dois usuários de teste.
"""
import json, os, sys

URL_NC = os.environ.get("NC_URL", "https://nextcloud.teste.beta.test")
DOMINIO = os.environ.get("MAIL_DOMAIN", "teste.beta.test")
JITSI_URL = os.environ.get("JITSI_URL", "https://jitsi.teste.beta.test")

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
    r["bruteForceProtected"] = False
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
    nc["redirectUris"] = [f"{URL_NC}/apps/user_oidc/code"]
    nc["webOrigins"] = [URL_NC]
    nc["rootUrl"] = URL_NC
    nc["attributes"]["post.logout.redirect.uris"] = f"{URL_NC}/*"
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
    # Jitsi: o token do Keycloak vira o JWT da sala. O Prosody exige sub, room e aud; sub e room são fixos aqui.
    # Sem o escopo "basic" (que traria o sub do usuário) para o sub fixo não colidir.
    def fixo(nome, claim, valor):
        return m(nome, "oidc-hardcoded-claim-mapper", **{"claim.name": claim, "claim.value": valor, "jsonType.label": "String"})
    r["clients"].append({
        "clientId": "app-jitsi", "name": "Jitsi Meet (token da sala)",
        "enabled": True, "protocol": "openid-connect", "publicClient": True,
        "standardFlowEnabled": True, "directAccessGrantsEnabled": True,
        "redirectUris": [f"{JITSI_URL}/*"],
        "attributes": {"pkce.code.challenge.method": "S256"},
        "defaultClientScopes": [],
        "protocolMappers": [
            mapeador_aud("aud-jitsi", "beta-jitsi"),
            fixo("jitsi-sub", "sub", "meet.jitsi"),
            fixo("jitsi-room", "room", "*"),
            m("jitsi-user-name", "oidc-usermodel-attribute-mapper", **{"user.attribute": "username", "claim.name": "context.user.name", "jsonType.label": "String"}),
            m("jitsi-user-email", "oidc-usermodel-attribute-mapper", **{"user.attribute": "email", "claim.name": "context.user.email", "jsonType.label": "String"}),
        ],
    })

    usuarios = []
    for nome, sobrenome in (("ana", "Teste"), ("bruno", "Teste")):
        usuarios.append({
            "username": nome, "enabled": True, "emailVerified": True,
            "firstName": nome.capitalize(), "lastName": sobrenome,
            "email": f"{nome}@{DOMINIO}",
            "groups": ["/beta-servidor"],
            "credentials": [{"type": "password", "temporary": False,
                             "value": os.environ["BETA_LAB_SENHA_USUARIOS"]}],
        })
    r["users"] = usuarios
    json.dump(r, open(sai, "w"), indent=2, ensure_ascii=False)
    print(f"realm {r['realm']}: clientes {[c['clientId'] for c in r['clients']]}, usuários {[u['username'] for u in usuarios]}")


main()
