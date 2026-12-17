#!/usr/bin/env python3
"""Escreve uma tabela de particoes GPT (com MBR de protecao e copia de reserva) em um arquivo ou dispositivo.

Uso: gpt.py escrever ALVO --tamanho-bytes N --particao NOME:TIPO:INICIO_LBA:SETORES [--particao ...]
  TIPO: esp | dados      (esp = EFI System, dados = Microsoft Basic Data, que Windows, macOS e Linux leem)
  Setores de 512 bytes. Sem dependencia de sgdisk, sfdisk ou gpt (o gpt do macOS exige root para criar).
  Escreve so nos primeiros 34 setores e nos ultimos 33 do alvo. Nao apaga o conteudo das particoes.
  gpt.py mostrar ALVO --tamanho-bytes N     # imprime as particoes lidas e confere os CRCs
"""
import binascii
import os
import struct
import sys
import uuid

SETOR = 512
TIPOS = {
    "esp": uuid.UUID("C12A7328-F81F-11D2-BA4B-00A0C93EC93B"),
    "dados": uuid.UUID("EBD0A0A2-B9E5-4433-87C0-68B6B72699C7"),
}
ENTRADAS = 128
TAM_ENTRADA = 128


def crc(b):
    return binascii.crc32(b) & 0xFFFFFFFF


def montar(total_setores, particoes, guid_disco):
    ultimo_usavel = total_setores - 1 - 33
    primeiro_usavel = 34
    tabela = bytearray(ENTRADAS * TAM_ENTRADA)
    for i, (nome, tipo, ini, n) in enumerate(particoes):
        if ini < primeiro_usavel or ini + n - 1 > ultimo_usavel:
            raise SystemExit("particao %s fora da area usavel (%d..%d)" % (nome, primeiro_usavel, ultimo_usavel))
        e = TIPOS[tipo].bytes_le + uuid.uuid4().bytes_le + struct.pack("<QQQ", ini, ini + n - 1, 0) + nome.encode("utf-16-le").ljust(72, b"\0")
        tabela[i * TAM_ENTRADA:(i + 1) * TAM_ENTRADA] = e
    crc_tab = crc(bytes(tabela))

    def cabecalho(meu, outro, inicio_tabela):
        h = bytearray(92)
        h[0:8] = b"EFI PART"
        struct.pack_into("<IIIIQQQQ", h, 8, 0x00010000, 92, 0, 0, meu, outro, primeiro_usavel, ultimo_usavel)
        h[56:72] = guid_disco.bytes_le
        struct.pack_into("<QIII", h, 72, inicio_tabela, ENTRADAS, TAM_ENTRADA, crc_tab)
        struct.pack_into("<I", h, 16, crc(bytes(h)))
        return bytes(h).ljust(SETOR, b"\0")

    prim = cabecalho(1, total_setores - 1, 2)
    resv = cabecalho(total_setores - 1, 1, total_setores - 33)
    mbr = bytearray(SETOR)
    mbr[446:462] = struct.pack("<BBBBBBBBII", 0, 0, 2, 0, 0xEE, 0xFF, 0xFF, 0xFF, 1, min(total_setores - 1, 0xFFFFFFFF))
    mbr[510:512] = b"\x55\xaa"
    return bytes(mbr), prim, bytes(tabela), resv


def escrever(alvo, total_bytes, particoes):
    total = total_bytes // SETOR
    if total < 2048 + 34 + 33:
        raise SystemExit("alvo pequeno demais")
    mbr, prim, tab, resv = montar(total, particoes, uuid.uuid4())
    with open(alvo, "r+b", buffering=0) as f:
        f.seek(0)
        f.write(mbr + prim + tab + b"\0" * (2048 * SETOR - len(mbr) - len(prim) - len(tab)))
        f.seek((total - 33) * SETOR)
        f.write(tab + resv)
        os.fsync(f.fileno())


def ler(alvo, total_bytes):
    total = total_bytes // SETOR
    with open(alvo, "rb") as f:
        f.seek(SETOR)
        h = f.read(92)
        if h[:8] != b"EFI PART":
            raise SystemExit("sem GPT")
        crc_h = struct.unpack_from("<I", h, 16)[0]
        hz = bytearray(h); hz[16:20] = b"\0\0\0\0"
        if crc(bytes(hz)) != crc_h:
            raise SystemExit("CRC do cabecalho primario invalido")
        _, _, _, _, ini_tab, n, tam, crc_tab = struct.unpack_from("<QIIIQ", h, 72)[0:1] + struct.unpack_from("<QIII", h, 72)[1:] if False else (0, 0, 0, 0, *struct.unpack_from("<QIII", h, 72))
        f.seek(ini_tab * SETOR)
        tab = f.read(n * tam)
        if crc(tab) != crc_tab:
            raise SystemExit("CRC da tabela invalido")
        f.seek((total - 1) * SETOR)
        if f.read(8) != b"EFI PART":
            raise SystemExit("copia de reserva ausente no fim do alvo")
    saida = []
    for i in range(n):
        e = tab[i * tam:(i + 1) * tam]
        if e[:16] == b"\0" * 16:
            continue
        ini, fim = struct.unpack_from("<QQ", e, 32)
        nome = e[56:128].decode("utf-16-le").rstrip("\0")
        saida.append((nome, ini, fim - ini + 1))
    return saida


def main(a):
    if len(a) < 3 or a[1] not in ("escrever", "mostrar"):
        print(__doc__, file=sys.stderr)
        return 2
    alvo, total, parts = a[2], None, []
    r = a[3:]
    while r:
        if r[0] == "--tamanho-bytes":
            total = int(r[1])
        elif r[0] == "--particao":
            nome, tipo, ini, n = r[1].rsplit(":", 3)
            if tipo not in TIPOS:
                raise SystemExit("tipo desconhecido: " + tipo)
            parts.append((nome, tipo, int(ini), int(n)))
        else:
            raise SystemExit("opcao desconhecida: " + r[0])
        r = r[2:]
    if not total:
        raise SystemExit("falta --tamanho-bytes")
    if a[1] == "escrever":
        escrever(alvo, total, parts)
    for nome, ini, n in ler(alvo, total):
        print("%s\t%d\t%d" % (nome, ini, n))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
