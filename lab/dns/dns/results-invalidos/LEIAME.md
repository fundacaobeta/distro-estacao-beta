# Tentativas descartadas

| Arquivo | Por que foi descartado |
|---|---|
| `perf-blocky-*.txt`, `summary.txt` | Primeira rodada do Blocky. O contêiner não tem `sh`, então a RAM `anon` e a CPU saíram com erro de execução (`exec: "sh": executable file not found`). Os QPS (43,4 mil) são compatíveis com a rodada válida (48,3 mil), mas a rodada ficou sem as medidas de RAM e foi refeita com `lib.sh` tolerante (`n/d`). |
| `pihole-1a-tentativa-contenir-parou.txt` | O Pi-hole parou depois da carga máxima (14,7 mil QPS, depois `stats=0B` e 100% de perda a 5.000 QPS). Mesma causa da linha seguinte (identificada depois). |
| `pihole-shm64-falha.txt`, `pihole-crash-shm64.log`, `pihole-shm64-perf-*.txt` | Mesma falha, com a causa identificada: `/dev/shm` de 64 MB (padrão do Docker). O FTL alertou "Shared memory shortage, 91% used" e saiu com status 1. Os 14.950 QPS e a CPU negativa dessa rodada não valem. O `run-pihole.sh` agora usa `--shm-size 512m`; a rodada válida está em `../results/`. |
| `technitium-config-invalida.txt` | O bloqueio nunca ficou ativo (a sonda esperou 355 s e voltou vazia, `r=`) e a vazão ficou em ~170 QPS com 50% de perda, ou seja, também sob o limite de consultas por minuto. Nem a RAM com lista nem a vazão representam o filtro funcionando. |
| `technitium-qpm-padrao.txt` | Bloqueio ativo, mas com o limite padrão de consultas por minuto (QPM) por cliente: vazão de 163 QPS e 50% de perda. A medição reflete a política de limite, não o resolvedor. A rodada válida libera a sub-rede do teste (`qpmLimitBypassList`). |
| `summary-agh-copia-parcial.txt` | Cópia parcial do `summary.txt` (até a primeira rodada do AdGuard Home). Mantida só como histórico; os mesmos números estão em `../results/summary.txt`. |
