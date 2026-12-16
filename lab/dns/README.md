# Laboratório de DNS e de logs de DNS (estudo de dimensionamento, #51)

Este diretório reúne os scripts e os resultados que sustentam o estudo de dimensionamento do filtro de DNS e a comparação de armazenamento de logs. Os números são de laboratório e não substituem um teste em hardware x86 real.

## O que há aqui
| Caminho | Conteúdo |
|---|---|
| `dns/preparar.sh` | Cria a rede `dnslab`, a imagem de ferramentas (dnsperf, unbound, dig), baixa as listas, gera consultas e sobe o servidor de listas (`dl-nginx`) e o resolvedor "stub" (`dl-stub`, responde 10.9.9.9 a qualquer nome) |
| `dns/gen-data.py` | Une as listas HaGeZi `tif` e `ultimate` (1.083.584 domínios únicos) e gera `blocklist.txt`, `blocklist-adblock.txt`, a zona RPZ e 1 milhão de consultas (85% permitidas, distribuição Zipf sobre 150 mil nomes; 15% bloqueáveis). Semente fixa: a saída é idêntica à usada nas medições (sha256 da lista de consultas conferido) |
| `dns/lib.sh` | Funções comuns: leitura de RAM (`docker stats` e cgroup `anon`), CPU do contêiner, dnsperf, sonda de bloqueio e o roteiro `bench` |
| `dns/run-*.sh` | Um script por solução: AdGuard Home (`on`/`off` para o log de consultas), Blocky, PowerDNS Recursor com RPZ, Pi-hole v6, Technitium, Unbound com RPZ |
| `dns/conf/` | Configurações de cada solução, do stub e do nginx |
| `dns/results/` | Resultados válidos: `summary.txt` (tudo, em ordem de execução) e `perf-*-{warm,max,5k}.txt` (saída completa do dnsperf) |
| `dns/results-invalidos/` | Tentativas descartadas, com o motivo em `LEIAME.md` |
| `dns/MANIFESTO-LISTAS.txt` | URL e sha256 das listas. As listas não estão aqui |
| `observabilidade/` | Medição de bytes por linha de log de DNS no VictoriaLogs e no Loki (`gen-logs.py`, `push-loki.py`, `loki.yaml`, `vl-disk.txt`, `loki-disk.txt`) |

## Método (resumo)
- Cada resolvedor roda num contêiner limitado a **2 CPUs** (`CPUS=2`), na rede `dnslab`, com o stub como upstream.
- Carga com `dnsperf` 2.10 num contêiner de 4 CPUs: 20 s de aquecimento (100 clientes, 500 consultas em voo), **30 s de carga máxima** (200 clientes, 4 threads, 500 em voo) e **20 s a 5.000 QPS fixos**.
- A RAM é medida em cinco pontos (sem lista, com lista, após aquecimento, após carga, final). A CPU vem do `cpu.stat` do cgroup durante a carga máxima.
- Host: Docker Desktop em macOS, VM arm64 com 10 CPUs e 7,7 GiB. Outras cargas de Docker rodaram em paralelo durante parte das medições, o que explica parte da variação (ver limites).

## Como reproduzir
```
cd dns
./preparar.sh
./run-blocky.sh          # idem run-unbound.sh, run-pdns.sh, run-agh.sh [on|off], run-pihole.sh, run-technitium.sh
cat results/summary.txt
```
Cada `run-*.sh` apaga e recria apenas o seu contêiner `dl-<nome>`. Requer Docker, curl, python3 e cerca de 2 GB de disco para as listas e imagens. Não precisa de root.

Logs (opcional): `python3 observabilidade/gen-logs.py dns/queries/queries.txt 1000000 logs.ndjson`, depois subir `victoriametrics/victoria-logs` (`/insert/jsonline`) e `grafana/loki` (com `observabilidade/loki.yaml`, `push-loki.py URL TENANT ARQUIVO`), e medir o disco como em `vl-disk.txt` e `loki-disk.txt`.

## Limites (leia antes de usar os números)
1. **Arquitetura e emulação.** Medido em arm64 nativo no Docker Desktop. Em x86-64 de servidor o custo por consulta pode ser maior ou menor. O dimensionamento do estudo usa margem de 2x. (não verificado em x86)
2. **Upstream trivial.** O stub responde na hora e o conjunto de consultas é pequeno (150 mil nomes com Zipf), então quase tudo vem do cache. O custo de recursão real (cache frio, RTT de internet) não está medido. O hit rate real de um órgão (não verificado) tende a ser menor.
3. **Variação do AdGuard Home.** Três execuções deram 3.183, 5.849 e 8.336 QPS máximos. Provável causa: disputa de CPU com outros contêineres no mesmo Docker Desktop (não isolado). Use o intervalo, não um número.
4. **Blocky.** O contêiner não tem `sh`: não há RAM `anon` nem CPU por cgroup. A RAM é a do `docker stats`.
5. **Technitium.** O campo "latência máxima" do dnsperf aparece com valor absurdo (4,15 bilhões de s) na rodada de 5.000 QPS. É defeito do contador e deve ser ignorado. A latência média é confiável.
6. **Pi-hole.** A primeira rodada válida só saiu depois de aumentar `/dev/shm` para 512 MB (padrão do Docker: 64 MB; o FTL cai com 91% de uso). Os números de `results/` são da segunda rodada, feita em 16/12/2026.
7. **Cargas curtas.** 30 s de máximo e 20 s a 5.000 QPS não mostram vazamento de memória nem degradação em horas. Teste de 24 h: não feito.
8. **Logs sintéticos.** Os bytes por linha de log (VictoriaLogs e Loki) vêm de 1 milhão de linhas sintéticas de 256 bytes. Dados reais podem comprimir menos.
9. **Não medido:** DoH/DoT, DNSSEC ativo nos filtros, listas por grupo de clientes, alta disponibilidade, Kerberos/SRV passando pelo filtro (CA1 da spec).
