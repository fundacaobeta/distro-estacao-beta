"""Interface de pergunta em modo texto. Sem curses e sem dependencia: serve a leitor de tela (R14).

Entrada e saida injetaveis (testes usam listas). A TI se autentica por PIN antes de qualquer
pergunta. O instalador nunca pergunta nada ao servidor publico.
"""
from collections import namedtuple

from . import ti
from .catalogo import EDICOES
from .erros import ErroCancelado, ErroDecisao

Resposta = namedtuple("Resposta", "perfil modulos_extra edicao_forcada justificativa")
MAX_TENTATIVAS = 5


def _ler(entrada, saida, texto):
    saida(texto)
    try:
        v = entrada().strip()
    except EOFError:
        raise ErroCancelado("entrada encerrada antes do fim das perguntas")
    if v.lower() in ("q", "sair"):
        raise ErroCancelado("instalacao cancelada pela TI")
    return v


def _escolher(entrada, saida, titulo, itens):
    """itens: lista de (id, rotulo). Aceita numero ou id."""
    saida(titulo)
    for i, (_id, rot) in enumerate(itens, 1):
        saida("  %d) %s" % (i, rot))
    for _ in range(MAX_TENTATIVAS):
        v = _ler(entrada, saida, "Escolha (numero ou nome, q para sair): ")
        if v.isdigit() and 1 <= int(v) <= len(itens):
            return itens[int(v) - 1][0]
        for _id, _rot in itens:
            if v == _id:
                return _id
        saida("Opcao invalida.")
    raise ErroDecisao("muitas respostas invalidas", "entrada_invalida")


def _sim_nao(entrada, saida, texto, padrao=False):
    v = _ler(entrada, saida, texto + (" [S/n] " if padrao else " [s/N] ")).lower()
    return padrao if v == "" else v in ("s", "sim", "y", "yes")


def perguntar(catalogo, hw, esfera, sugerir, modulos_sugeridos, ler_pin, derivado_pin, entrada, saida):
    """`sugerir(perfil_id)` devolve a edicao sugerida para o perfil (regra de decidir.py)."""
    ti.autenticar(ler_pin, derivado_pin)
    saida("Estacao Beta: instalador. Maquina com %s GB de RAM, CPU x86-64-v%s, disco %s, %s."
          % (hw["ram_nominal_gb"], hw["cpu_nivel"], hw["disco_tipo"], hw["firmware"]))
    fam = _escolher(entrada, saida, "Qual a familia de uso desta maquina?",
                    [(f, f) for f in catalogo.familias(esfera)])
    itens = []
    for pid in catalogo.ids(esfera, fam):
        p = catalogo.perfis[pid]
        nota = "" if (hw["ram_nominal_gb"] or 0) >= p["ram_min_gb"] else " [RAM abaixo do minimo de %d GB]" % p["ram_min_gb"]
        itens.append((pid, "%s: %s%s" % (pid, p["descricao"], nota)))
    perfil = _escolher(entrada, saida, "Qual o perfil de uso?", itens)
    extras = []
    for m in modulos_sugeridos:
        if _sim_nao(entrada, saida, "Periferico detectado sugere o modulo %s (%s). Aplicar?" % (m, catalogo.modulos[m]["descricao"])):
            extras.append(m)
    sug = sugerir(perfil)
    forcada, just = None, None
    v = _ler(entrada, saida, "Edicao sugerida: %s. Enter aceita; ou digite %s: " % (sug, "/".join(EDICOES)))
    if v:
        if v not in EDICOES:
            raise ErroDecisao("edicao desconhecida: %r" % v, "edicao_invalida")
        if v != sug:
            just = _ler(entrada, saida, "Justificativa para trocar a edicao (fica registrada): ")
            if not just:
                raise ErroDecisao("forcar a edicao exige justificativa", "justificativa_ausente")
            forcada = v
    saida("Resumo: perfil=%s modulos_extra=%s edicao=%s" % (perfil, ",".join(extras) or "-", forcada or sug))
    if not _sim_nao(entrada, saida, "Confirmar?", padrao=True):
        raise ErroCancelado("instalacao nao confirmada")
    return Resposta(perfil, sorted(extras), forcada, just)
