#!/usr/bin/env python3
"""Emite os documentos JSON que a Fundacao assina: autorizacao de tenant e lista de revogacao.
(So gera o JSON; a assinatura e feita por assinar.sh com o minisign.)

    emitir.py autorizacao --tenant T --pub tenant.pub --dias 365 --serial 1 --saida FILE
    emitir.py revogacao --serial 3 --dias 7 [--revogar-chave ID]... [--proibir-pacote HASH]...
                        [--proibir-nucleo VERSAO]... --saida FILE
"""
import argparse
import datetime as dt
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import minisign_py as ms  # noqa: E402


def _agora(texto):
    d = dt.datetime.fromisoformat(texto.replace("Z", "+00:00")) if texto else dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
    return d if d.tzinfo else d.replace(tzinfo=dt.timezone.utc)


def _fmt(d):
    return d.strftime("%Y-%m-%dT%H:%M:%SZ")


def _gravar(caminho, doc):
    Path(caminho).write_text(json.dumps(doc, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    a1 = sub.add_parser("autorizacao")
    a1.add_argument("--tenant", required=True)
    a1.add_argument("--pub", required=True)
    a1.add_argument("--dias", type=int, required=True)
    a1.add_argument("--serial", type=int, required=True)
    a1.add_argument("--agora")
    a1.add_argument("--saida", required=True)
    r1 = sub.add_parser("revogacao")
    r1.add_argument("--serial", type=int, required=True)
    r1.add_argument("--dias", type=int, required=True)
    r1.add_argument("--revogar-chave", action="append", default=[])
    r1.add_argument("--proibir-pacote", action="append", default=[])
    r1.add_argument("--proibir-nucleo", action="append", default=[])
    r1.add_argument("--agora")
    r1.add_argument("--saida", required=True)
    a = ap.parse_args(argv)
    agora = _agora(a.agora)
    if a.cmd == "autorizacao":
        if not re.fullmatch(r"[a-z0-9]([a-z0-9-]*[a-z0-9])?", a.tenant):
            ap.error("tenant deve ser um slug (a-z, 0-9 e hifen)")
        chave = ms.ler_chave_publica(Path(a.pub).read_text(encoding="utf-8"))
        _gravar(a.saida, {"esquema": "beta.autorizacao/v1", "tenant": a.tenant, "chave_publica": chave.texto(),
                          "id_chave": chave.id_hex, "serial": a.serial, "valido_de": _fmt(agora),
                          "valido_ate": _fmt(agora + dt.timedelta(days=a.dias))})
    else:
        for h in a.proibir_pacote:
            if not re.fullmatch(r"[0-9a-f]{64}", h):
                ap.error(f"hash invalido: {h}")
        _gravar(a.saida, {"esquema": "beta.revogacao/v1", "serial": a.serial, "emitida_em": _fmt(agora),
                          "valida_ate": _fmt(agora + dt.timedelta(days=a.dias)),
                          "chaves_revogadas": sorted(set(a.revogar_chave)),
                          "pacotes_proibidos": sorted(set(a.proibir_pacote)),
                          "nucleo_versoes_proibidas": sorted(set(a.proibir_nucleo))})
    return 0


if __name__ == "__main__":
    sys.exit(main())
