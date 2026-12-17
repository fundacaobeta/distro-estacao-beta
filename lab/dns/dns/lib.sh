#!/usr/bin/env bash
# Funções comuns do laboratório de DNS. Uso: source lib.sh
LAB=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
NET=dnslab
CPUS=${CPUS:-2}
mem() { # $1 container -> "docker_stats_MiB cgroup_anon_MiB"
  local c=$1
  local ds anon
  ds=$(docker stats --no-stream --format '{{.MemUsage}}' $c | awk '{print $1}')
  anon=$(docker exec $c sh -c "awk '/^anon /{printf \"%.1f\", \$2/1048576}' /sys/fs/cgroup/memory.stat" 2>/dev/null || true); case "$anon" in [0-9]*) ;; *) anon=n/d;; esac
  echo "stats=$ds anon_MiB=$anon"
}
cgcpu() { local v; v=$(docker exec $1 sh -c "awk '/^usage_usec/{print \$2}' /sys/fs/cgroup/cpu.stat" 2>/dev/null); case "$v" in [0-9]*) echo $v;; *) echo 0;; esac; }
perf() { # $1 ip  $2 label  $3.. extra dnsperf args
  local ip=$1 label=$2; shift 2
  docker run --rm --network $NET --cpus 4 -v $LAB/queries:/q:ro dnslab-tools \
    dnsperf -s $ip -d /q/queries.txt -t 3 "$@" 2>&1 | tee $LAB/results/perf-$label.txt \
    | grep -E "Queries sent|Queries completed|Queries lost|Run time|Queries per second|Average Latency|Response codes"
}
probe() { # $1 ip
  echo "bloqueado: $(docker run --rm --network $NET dnslab-tools dig +short +time=3 @$1 "$(cat "$LAB/queries/probe-blocked.txt")" A | tr '\n' ' ')"
  echo "permitido: $(docker run --rm --network $NET dnslab-tools dig +short +time=3 @$1 www1.site1.exemplo1.com.br A | tr '\n' ' ')"
}
bench() { # $1 container $2 ip $3 name
  local c=$1 ip=$2 n=$3
  echo "## $n: RAM ociosa com lista: $(mem $c)" | tee -a $LAB/results/summary.txt
  probe $ip | tee -a $LAB/results/summary.txt
  perf $ip $n-warm -c 100 -q 500 -T 4 -l 20 >/dev/null
  echo "## $n: RAM após aquecimento: $(mem $c)" | tee -a $LAB/results/summary.txt
  local c0; c0=$(cgcpu $c)
  echo "## $n: carga máxima (30 s, 200 clientes, 4 threads)" | tee -a $LAB/results/summary.txt
  perf $ip $n-max -c 200 -q 500 -T 4 -l 30 | tee -a $LAB/results/summary.txt
  local c1; c1=$(cgcpu $c)
  echo "cpu_usec_container=$((c1-c0))" | tee -a $LAB/results/summary.txt
  echo "## $n: RAM após carga: $(mem $c)" | tee -a $LAB/results/summary.txt
  echo "## $n: 5000 QPS fixos (20 s)" | tee -a $LAB/results/summary.txt
  perf $ip $n-5k -c 100 -q 500 -T 2 -Q 5000 -l 20 | tee -a $LAB/results/summary.txt
  echo "## $n: RAM final: $(mem $c)" | tee -a $LAB/results/summary.txt
}
