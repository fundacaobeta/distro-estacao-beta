#!/usr/bin/env python3
"""Gera as imagens simples do tema (PNG sem dependencias). Arte propria, sem marca de terceiros.

theme_frame.png: faixa em degrade azul-petroleo para verde.
theme_ntp_background.png: fundo liso claro com uma faixa fina na base.
Uso: gerar_imagens.py [diretorio_de_saida]
"""
import struct
import sys
import zlib
import os


def png(largura, altura, pixel):
    linhas = bytearray()
    for y in range(altura):
        linhas.append(0)
        for x in range(largura):
            linhas.extend(pixel(x, y))

    def bloco(tipo, dados):
        c = struct.pack(">I", len(dados)) + tipo + dados
        return c + struct.pack(">I", zlib.crc32(tipo + dados) & 0xFFFFFFFF)

    return (b"\x89PNG\r\n\x1a\n"
            + bloco(b"IHDR", struct.pack(">IIBBBBB", largura, altura, 8, 2, 0, 0, 0))
            + bloco(b"IDAT", zlib.compress(bytes(linhas), 9))
            + bloco(b"IEND", b""))


def mistura(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def frame(x, y):
    return mistura((0x0B, 0x3C, 0x5D), (0x1B, 0x7F, 0x6B), x / 599)


def ntp(x, y):
    return (0x1B, 0x7F, 0x6B) if y >= 596 else (0xF4, 0xF7, 0xF6)


if __name__ == "__main__":
    saida = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "imagens")
    os.makedirs(saida, exist_ok=True)
    with open(os.path.join(saida, "theme_frame.png"), "wb") as f:
        f.write(png(600, 80, frame))
    with open(os.path.join(saida, "theme_ntp_background.png"), "wb") as f:
        f.write(png(600, 600, ntp))
