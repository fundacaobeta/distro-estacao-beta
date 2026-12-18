#!/usr/bin/env python3
"""Resume um resultado XCCDF do OpenSCAP: nota, contagem por resultado e a lista de regras reprovadas.
Uso: resumir-scap.py resultado.xml [--titulos conteudo-ds.xml]"""
import sys
import xml.etree.ElementTree as ET
from collections import Counter

NS = "{http://checklists.nist.gov/xccdf/1.2}"


def main(arq, ds=None):
    arvore = ET.parse(arq).getroot()
    tr = arvore if arvore.tag == NS + "TestResult" else arvore.find(".//" + NS + "TestResult")
    perfil = tr.find(NS + "profile").get("idref")
    notas = {s.get("system"): (s.text, s.get("maximum")) for s in tr.findall(NS + "score")}
    nota, maximo = notas.get("urn:xccdf:scoring:default", ("?", "?"))
    cont, reprovadas = Counter(), []
    for rr in tr.findall(NS + "rule-result"):
        r = rr.find(NS + "result").text
        cont[r] += 1
        if r == "fail":
            reprovadas.append((rr.get("idref").replace("xccdf_org.ssgproject.content_rule_", ""), rr.get("severity")))
    print(f"perfil: {perfil}")
    print(f"nota (score padrão do OpenSCAP): {float(nota):.2f} de {maximo}")
    print("resultados: " + ", ".join(f"{k}={v}" for k, v in sorted(cont.items())))
    pass_, fail = cont.get("pass", 0), cont.get("fail", 0)
    if pass_ + fail:
        print(f"aprovadas entre as avaliadas (pass/(pass+fail)): {100.0 * pass_ / (pass_ + fail):.1f}%")
    print(f"reprovadas ({len(reprovadas)}):")
    for regra, sev in sorted(reprovadas):
        print(f"  {sev or '-':8} {regra}")


if __name__ == "__main__":
    main(sys.argv[1])
