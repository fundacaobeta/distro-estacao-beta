#!/usr/bin/env python3
"""Host de mensagens nativas falso (br.beta.agente). Grava cada mensagem recebida em $BETA_NM_LOG (NDJSON)
e responde como o agente: op config -> catalogo; op eventos -> ok."""
import json, os, struct, sys

LOG = os.environ.get("BETA_NM_LOG", "/tmp/beta-nm.log")
CATALOGO = [d for d in os.environ.get("BETA_NM_CATALOGO", "").split(",") if d]


def ler():
    cab = sys.stdin.buffer.read(4)
    if len(cab) < 4:
        return None
    (n,) = struct.unpack("=I", cab)
    return json.loads(sys.stdin.buffer.read(n).decode("utf-8"))


def enviar(obj):
    dados = json.dumps(obj).encode("utf-8")
    sys.stdout.buffer.write(struct.pack("=I", len(dados)) + dados)
    sys.stdout.buffer.flush()


while True:
    msg = ler()
    if msg is None:
        break
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(json.dumps({"origem_chamada": sys.argv[1:2], "msg": msg}) + "\n")
    if msg.get("op") == "config":
        enviar({"v": 1, "catalogo_aprovado": CATALOGO, "coleta": {"saas": True}})
    elif msg.get("op") == "eventos":
        enviar({"v": 1, "ok": True, "aceitos": len(msg.get("eventos", []))})
    else:
        enviar({"v": 1, "ok": False})
