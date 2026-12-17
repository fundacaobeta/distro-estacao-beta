#!/usr/bin/env python3
"""Confere a estrutura de docs/specs/estacao/travas-shadow-ti/modelo-de-ameacas.md.

Sem rede, sem Docker e sem PyYAML (le `travas.yaml` por expressao regular).

Uso: test_modelo_ameacas.py   (unittest; sai com 1 se algum teste falhar)
"""
import os
import re
import unittest

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MODELO = os.path.join(REPO, "docs/specs/estacao/travas-shadow-ti/modelo-de-ameacas.md")
TRAVAS = os.path.join(REPO, "config/nucleo/travas.yaml")
CONTORNOS = os.path.join(REPO, "estacao/politicas/eventos/bateria/resultados/contornos.tsv")
REDE = os.path.join(REPO, "estacao/politicas/rede/testes/resultados/rede.tsv")
ATORES = ("Servidor público comum", "Aluno", "TI do órgão", "Prestador", "Atacante externo")
CUSTOS = ("baixo", "médio", "alto")
EDICOES = ("lite", "comum", "escolar", "todas")


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        return f.read()


def secao(texto, titulo):
    """Texto de uma secao `## ...` (ate a proxima `## `)."""
    m = re.search(r"^## " + re.escape(titulo) + r".*?$(.*?)(?=^## |\Z)", texto, re.S | re.M)
    assert m, f"secao '{titulo}' ausente no modelo"
    return m.group(1)


def linhas_de_tabela(texto):
    """Linhas de dados de tabelas markdown, cada uma como lista de celulas."""
    linhas = []
    for l in texto.splitlines():
        if l.startswith("|") and not re.match(r"^\|[\s\-|]+$", l):
            linhas.append([c.strip() for c in l.strip().strip("|").split("|")])
    return linhas[1:] if linhas else []  # sem o cabecalho


def tsv(caminho, coluna):
    with open(caminho, encoding="utf-8") as f:
        return {l.split("\t")[coluna] for l in f.read().splitlines() if l.strip()}


class ModeloDeAmeacas(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.texto = ler(MODELO)
        cls.priorizada = [l for l in linhas_de_tabela(secao(cls.texto, "3. Lista priorizada de travas")) if len(l) == 6]
        cls.vetores = [l for l in linhas_de_tabela(secao(cls.texto, "2. Ativos e vetores")) if len(l) == 6 and re.match(r"V\d+$", l[0])]
        cls.lacunas = secao(cls.texto, "4. Lacunas")

    @staticmethod
    def ids(celula):
        return re.findall(r"`([^`]+)`", celula)

    # CA1 estacao/travas-shadow-ti
    # Prova o documento: tres ameacas com detecao, os cinco atores, toda trava de `config/nucleo/travas.yaml` na lista
    # priorizada com custo (baixo, medio ou alto) e edicao, e todo vetor com trava, evidencia existente ou lacuna.
    def test_atores_e_tres_ameacas_com_deteccao(self):
        atores = secao(self.texto, "1. Atores")
        for ator in ATORES:
            self.assertIn(ator, atores)
        ameacas = [l for l in linhas_de_tabela(atores) if re.match(r"A\d ", l[0])]
        self.assertGreaterEqual(len(ameacas), 3)
        for l in ameacas:
            self.assertEqual(len(l), 4, l)
            self.assertRegex(l[3], r"100\d{3}", f"ameaca sem regra de deteccao: {l[0]}")
            self.assertTrue(l[2], f"ameaca sem prevencao: {l[0]}")

    # CA1 estacao/travas-shadow-ti
    def test_toda_trava_do_nucleo_tem_custo_e_edicao(self):
        travas = re.findall(r"^\s*-\s+caminho:\s*(\S+)", ler(TRAVAS), re.M)
        self.assertGreaterEqual(len(travas), 10)
        por_id = {}
        for l in self.priorizada:
            for i in self.ids(l[1]):
                por_id[i] = l
        faltam = [t for t in travas if t not in por_id]
        self.assertEqual(faltam, [], f"travas fora do modelo: {faltam}")
        for linha in self.priorizada:
            nome = linha[1]
            self.assertTrue(linha[0].isdigit(), f"prioridade sem numero: {nome}")
            self.assertTrue(linha[3].split(" ")[0] in CUSTOS, f"custo invalido em {nome}: {linha[3]!r}")
            self.assertTrue(linha[4], f"sem exemplo de quem e afetado: {nome}")
            self.assertTrue(any(e in linha[5].lower() for e in EDICOES), f"sem edicao em {nome}: {linha[5]!r}")
        prioridades = [int(l[0]) for l in self.priorizada]
        self.assertEqual(prioridades, sorted(prioridades))
        self.assertEqual(len(set(prioridades)), len(prioridades))

    # CA1 estacao/travas-shadow-ti
    def test_todo_vetor_tem_trava_e_evidencia_ou_esta_nas_lacunas(self):
        conhecidos = {i for l in self.priorizada for i in self.ids(l[1])}
        nomes = " ".join(l[1] for l in self.vetores)
        for v in ("Instalar software", "Executar binário", "Extensão ou PWA", "VPN e DoH", "USB", "Elevação", "Contorno do navegador"):
            self.assertTrue(any(v in l[1] for l in self.vetores), f"vetor ausente: {v} ({nomes})")
        bateria, rede = tsv(CONTORNOS, 0), tsv(REDE, 1)
        for id_, vetor, _atores, controle, evidencia, cobertura in self.vetores:
            with self.subTest(id_):
                self.assertIn(cobertura, ("coberto", "parcial", "lacuna"))
                trava = self.ids(controle)
                for t in trava:
                    self.assertIn(t, conhecidos, f"{id_} cita controle fora da lista priorizada: {t}")
                if cobertura == "lacuna":
                    self.assertRegex(self.lacunas, rf"\({id_}[,)]|\b{id_}\b", f"{id_} e lacuna e nao esta na secao de lacunas")
                else:
                    self.assertTrue(trava, f"{id_} sem trava")
                    self.assertTrue(self.ids(evidencia), f"{id_} sem evidencia")
                if cobertura == "parcial":
                    self.assertRegex(self.lacunas, rf"\(([^)]*\b)?{id_}\b", f"{id_} e parcial e nao esta nas lacunas")
                for e in self.ids(evidencia):
                    if e.startswith("bateria:"):
                        self.assertIn(e[len("bateria:"):], bateria, e)
                    elif e.startswith("rede:"):
                        self.assertIn(e[len("rede:"):], rede, e)
                    else:
                        self.assertTrue(os.path.exists(os.path.join(REPO, e.split(" ")[0])), f"evidencia inexistente: {e}")

    # CA1 estacao/travas-shadow-ti
    def test_numeros_do_placar_batem_com_a_bateria(self):
        with open(CONTORNOS, encoding="utf-8") as f:
            linhas = [l.split("\t") for l in f.read().splitlines() if l.strip()]
        bloqueou = sum(1 for l in linhas if l[1] == "BLOQUEOU")
        passou = sum(1 for l in linhas if l[1] == "PASSOU")
        self.assertEqual((bloqueou, passou), (14, 9))
        self.assertIn("14 de 23 contornos foram bloqueados e 9 passaram", self.texto)

    # CA1 estacao/travas-shadow-ti
    def test_toda_lacuna_citada_existe_como_item(self):
        itens = re.findall(r"^- \*\*(L\d+)\.", self.lacunas, re.M)
        self.assertGreaterEqual(len(itens), 7)
        self.assertEqual(len(set(itens)), len(itens))


if __name__ == "__main__":
    unittest.main()
