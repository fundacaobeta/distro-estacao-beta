#!/usr/bin/env python3
"""Gera a politica gerenciada do Chromium para certificado de cliente (token/A1) e para
a CA de TLS com restricao de nome. Saida deterministica (mesma entrada, mesmos bytes).

Politicas geradas (nenhuma repete as de chromium/camada-comum):
  AutoSelectCertificateForUrls   escolhe sozinho o certificado em sites do tenant
  CACertificatesWithConstraints  raiz de TLS (ex.: ICP-Brasil v10) so para os dominios dados

Entradas (argumento ou variavel BETA_*; o argumento vence):
  --urls         BETA_CERT_URLS         padroes de URL separados por virgula
  --emissor-cn   BETA_CERT_EMISSOR_CN   restringe a selecao ao emissor com este CN (opcional)
  --ca-tls       BETA_CERT_TLS_RAIZ     arquivo PEM da raiz de TLS (opcional)
  --ca-tls-dns   BETA_CERT_TLS_DNS      dominios permitidos para essa raiz (obrigatorio com --ca-tls)
  --saida        arquivo JSON de saida (ex.: /etc/chromium/policies/managed/61-beta-certificados.json)

Sem --urls nao ha autoselecao (o usuario escolhe no dialogo). A lista de URLs vem do
repositorio do tenant; nunca use "*" amplo, para nao apresentar o certificado a qualquer site.
"""
import argparse
import base64
import json
import os
import re
import subprocess
import sys


def lista(v):
    return [x.strip() for x in (v or "").split(",") if x.strip()]


def pem_para_der_b64(caminho):
    with open(caminho, "rb") as f:
        dados = f.read()
    m = re.search(rb"-----BEGIN CERTIFICATE-----(.+?)-----END CERTIFICATE-----", dados, re.S)
    if m:
        return re.sub(rb"\s+", b"", m.group(1)).decode()
    return base64.b64encode(dados).decode()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--urls", default=os.environ.get("BETA_CERT_URLS", ""))
    ap.add_argument("--emissor-cn", default=os.environ.get("BETA_CERT_EMISSOR_CN", ""))
    ap.add_argument("--ca-tls", default=os.environ.get("BETA_CERT_TLS_RAIZ", ""))
    ap.add_argument("--ca-tls-dns", default=os.environ.get("BETA_CERT_TLS_DNS", ""))
    ap.add_argument("--saida", required=True)
    a = ap.parse_args(argv)

    pol = {}
    urls = lista(a.urls)
    for u in urls:
        if u in ("*", "[*.]*", "https://*") or not re.match(r"^(https://|\[\*\.\])", u):
            print(f"erro: padrao de URL inseguro ou fora do formato https://...: {u}", file=sys.stderr)
            return 1
    if urls:
        filtro = {"ISSUER": {"CN": a.emissor_cn}} if a.emissor_cn else {}
        pol["AutoSelectCertificateForUrls"] = [
            json.dumps({"pattern": u, "filter": filtro}, sort_keys=True, separators=(",", ":")) for u in urls]
    if a.ca_tls:
        dns = lista(a.ca_tls_dns)
        if not dns:
            print("erro: --ca-tls exige --ca-tls-dns (a raiz de TLS so vale para dominios nomeados)", file=sys.stderr)
            return 1
        pol["CACertificatesWithConstraints"] = [
            {"certificate": pem_para_der_b64(a.ca_tls), "constraints": {"permitted_dns_names": dns}}]
    os.makedirs(os.path.dirname(os.path.abspath(a.saida)), exist_ok=True)
    with open(a.saida, "w", encoding="utf-8", newline="\n") as f:
        json.dump(pol, f, indent=2, sort_keys=True, ensure_ascii=False)
        f.write("\n")
    print(f"gravado: {a.saida} ({', '.join(sorted(pol)) or 'vazio'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
