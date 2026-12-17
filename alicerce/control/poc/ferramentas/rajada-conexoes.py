#!/usr/bin/env python3
"""Teste da causa das conexões recusadas no reinício sem chaves (ESTUDO.md §16.2).
Abre K conexões TCP novas contra GET /healthz, espalhadas em JANELA segundos (como os 2.000 agentes que sobem em 5 s e cada um abre
a sua conexão), e conta o resultado por tipo. Roda de dois lugares para separar o servidor do caminho até ele:
  no Mac, contra 127.0.0.1:8412 (o caminho do osquery-perf: Docker Desktop encaminha a porta para o contêiner);
  num contêiner da mesma rede do Fleet, contra beta-control-fleet-server:8080 (sem o encaminhador da porta).
Uso: rajada-conexoes.py HOST PORTA K JANELA [SEGURAR]
  SEGURAR (s): mantém cada conexão aberta depois da resposta (como os 2.000 agentes com conexões HTTP vivas), para medir o limite de conexões simultâneas.
  Sem SEGURAR, cada conexão fecha logo."""
import asyncio, collections, sys, time

host, porta, K, janela = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), float(sys.argv[4])
segurar = float(sys.argv[5]) if len(sys.argv) > 5 else 0

async def um(i, res, lat):
    await asyncio.sleep(janela * i / K)
    t = time.time()
    try:
        r, w = await asyncio.wait_for(asyncio.open_connection(host, porta), 20)
        w.write(f"GET /healthz HTTP/1.0\r\nHost: {host}\r\n\r\n".encode()); await w.drain()
        linha = await asyncio.wait_for(r.readline(), 30)
        res["ok" if b" 200" in linha else "resposta " + linha.decode(errors="replace").strip()[:40]] += 1
        if segurar: await asyncio.sleep(segurar)
        w.close()
    except ConnectionRefusedError: res["recusada"] += 1
    except ConnectionResetError: res["reset"] += 1
    except asyncio.TimeoutError: res["tempo esgotado"] += 1
    except Exception as e: res["outro: " + type(e).__name__ + " " + str(e)[:50]] += 1
    lat.append(time.time() - t)

async def main():
    res = collections.Counter(); lat = []
    await asyncio.gather(*(um(i, res, lat) for i in range(K)))
    lat.sort()
    print(f"{host}:{porta} K={K} janela={janela}s segurar={segurar}s -> " + ", ".join(f"{k}: {v}" for k, v in sorted(res.items())) +
          f"; latência mediana {lat[len(lat)//2]*1000:.0f} ms, p99 {lat[int(len(lat)*0.99)]*1000:.0f} ms, máx {lat[-1]*1000:.0f} ms")
asyncio.run(main())
