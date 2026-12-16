#!/usr/bin/env python3
"""Extrai da documentacao oficial do Keycloak (OpenAPI da Admin REST API) os nomes e tipos
das propriedades das representacoes usadas pelo renderizador do realm.

O resultado (representacoes.json) fica versionado: o teste valida o realm gerado contra ele,
sem rede. Rode este script (com rede) quando subir a versao do Keycloak:

    python3 extrair_representacoes.py [URL_OU_ARQUIVO] > representacoes.json

Fonte: https://www.keycloak.org/docs-api/latest/rest-api/openapi.json
"""
import hashlib
import json
import sys
import urllib.request

FONTE = "https://www.keycloak.org/docs-api/latest/rest-api/openapi.json"
USADAS = [
    "RealmRepresentation", "ClientRepresentation", "ProtocolMapperRepresentation",
    "RoleRepresentation", "RolesRepresentation", "GroupRepresentation",
    "IdentityProviderRepresentation", "IdentityProviderMapperRepresentation",
    "ComponentExportRepresentation", "ClientScopeRepresentation",
]


def main():
    alvo = sys.argv[1] if len(sys.argv) > 1 else FONTE
    if alvo.startswith("http"):
        bruto = urllib.request.urlopen(alvo, timeout=60).read()
    else:
        bruto = open(alvo, "rb").read()
    doc = json.loads(bruto)
    esquemas = doc["components"]["schemas"]
    saida = {"fonte": FONTE, "fonte_sha256": hashlib.sha256(bruto).hexdigest(),
             "versao_api": doc["info"]["version"], "representacoes": {}}
    for nome in USADAS:
        props = {}
        for k, v in esquemas[nome]["properties"].items():
            ref = v.get("$ref", "").rsplit("/", 1)[-1]
            item = (v.get("items") or {}).get("$ref", "").rsplit("/", 1)[-1]
            props[k] = {"tipo": v.get("type", "object" if ref else "?"), "ref": ref or None, "item_ref": item or None}
        saida["representacoes"][nome] = props
    json.dump(saida, sys.stdout, indent=1, sort_keys=True)
    print()


if __name__ == "__main__":
    main()
