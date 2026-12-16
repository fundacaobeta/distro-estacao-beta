#!/usr/bin/env python3
"""Assina e valida PDF (PAdES B-B) com a chave dentro de um token PKCS#11, em Linux, sem Java.

Usa o pyHanko (MIT) e o modulo PKCS#11 que a TI registrou (OpenSC, SoftHSM no teste, ou o do
fabricante). A chave privada nunca sai do token; o PIN vem de variavel de ambiente
(BETA_PIN), nunca de argumento nem de arquivo.

  assinar : pades_pkcs11.py assinar --modulo LIB.so --token ROTULO --cert-label X --chave-label Y \
                                     --entrada in.pdf --saida out.pdf [--campo Assinatura1]
  validar : pades_pkcs11.py validar --entrada out.pdf --confianca cadeia.pem

O que este script NAO faz: politica de assinatura ICP-Brasil (AD-RB), carimbo do tempo e
LTV. Sem elas, o Verificador do ITI pode aceitar a integridade e a cadeia, mas nao o perfil
da politica. Ver ESTUDO.md 4.4 e assinatura/roteiro-token-real.md [humano].
Instalacao do pyHanko (fora da imagem; a TI decide): pip install 'pyhanko[pkcs11]'
"""
import argparse
import os
import sys


def assinar(a):
    from pyhanko.pdf_utils.incremental_writer import IncrementalPdfFileWriter
    from pyhanko.config.pkcs11 import TokenCriteria
    from pyhanko.sign import fields, signers
    from pyhanko.sign.pkcs11 import PKCS11Signer, open_pkcs11_session

    pin = os.environ.get("BETA_PIN")
    if not pin:
        print("erro: defina BETA_PIN no ambiente", file=sys.stderr)
        return 2
    sessao = open_pkcs11_session(a.modulo, token_criteria=TokenCriteria(label=a.token), user_pin=pin)
    try:
        signer = PKCS11Signer(sessao, cert_label=a.cert_label, key_label=a.chave_label)
        meta = signers.PdfSignatureMetadata(
            field_name=a.campo, subfilter=fields.SigSeedSubFilter.PADES, md_algorithm="sha256")
        with open(a.entrada, "rb") as f, open(a.saida, "wb") as o:
            escritor = IncrementalPdfFileWriter(f)
            signers.PdfSigner(meta, signer=signer, new_field_spec=fields.SigFieldSpec(a.campo)).sign_pdf(
                escritor, output=o)
    finally:
        sessao.close()
    print(f"assinado: {a.saida}")
    return 0


def validar(a):
    from pyhanko.keys import load_certs_from_pemder
    from pyhanko.pdf_utils.reader import PdfFileReader
    from pyhanko.sign.validation import validate_pdf_signature
    from pyhanko_certvalidator import ValidationContext

    raizes = list(load_certs_from_pemder([a.confianca]))
    vc = ValidationContext(trust_roots=raizes, allow_fetching=False)
    with open(a.entrada, "rb") as f:
        leitor = PdfFileReader(f)
        sigs = leitor.embedded_signatures
        if not sigs:
            print("sem assinatura", file=sys.stderr)
            return 1
        ruim = 0
        for s in sigs:
            st = validate_pdf_signature(s, vc)
            print(f"{s.field_name}: intacta={st.intact} valida={st.valid} confiavel={st.trusted} "
                  f"modificacao={st.modification_level.name}")
            if not (st.intact and st.valid and st.trusted):
                ruim += 1
    return 1 if ruim else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("assinar")
    s.add_argument("--modulo", required=True)
    s.add_argument("--token", required=True)
    s.add_argument("--cert-label", required=True)
    s.add_argument("--chave-label", required=True)
    s.add_argument("--entrada", required=True)
    s.add_argument("--saida", required=True)
    s.add_argument("--campo", default="Assinatura1")
    v = sub.add_parser("validar")
    v.add_argument("--entrada", required=True)
    v.add_argument("--confianca", required=True)
    a = ap.parse_args()
    return assinar(a) if a.cmd == "assinar" else validar(a)


if __name__ == "__main__":
    sys.exit(main())
