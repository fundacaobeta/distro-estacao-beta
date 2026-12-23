# Placar do produto

<!-- Gerado por `make placar` (ferramentas/avaliacao/placar/gerar.py). Não edite à mão. -->

Cada linha vem de um arquivo de resultado do repositório. "Sem dado" quer dizer que o arquivo não existe ou está vazio. "Sem meta definida" quer dizer que nenhuma spec ou ADR fixa um número. A coluna Versão é o commit curto do repositório na hora da geração.
Os números são das rodadas indicadas na coluna Data, em contêiner (Debian 13 arm64 com Xvfb) quando a origem é `lab/`; não são medições em máquina real.

## Travas e contornos

A linha de mutação vem de `ferramentas/avaliacao/saida/mutacao.json`, que o Git ignora. Sem rodar `make avaliar`, ela aparece como sem dado.

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| Contornos de rede bloqueados, edição comum | 13 de 13 (100%) | todos os esperados (estacao/travas-shadow-ti R17, CA2) | 2026-12-16 | `estacao/politicas/rede/testes/resultados/rede.tsv` | f0ddce3 |
| Contornos de rede bloqueados, edição escolar | 16 de 16 (100%) | todos os esperados (estacao/travas-shadow-ti R17, CA2) | 2026-12-16 | `estacao/politicas/rede/testes/resultados/rede.tsv` | f0ddce3 |
| Contornos de rede bloqueados, edição lite | 13 de 13 (100%) | todos os esperados (estacao/travas-shadow-ti R17, CA2) | 2026-12-16 | `estacao/politicas/rede/testes/resultados/rede.tsv` | f0ddce3 |
| Contornos de execução e elevação bloqueados (uma configuração, sem coluna de edição) | 14 de 23 (61%); 9 passaram e estão registrados como lacuna | todos os contornos testados (estacao/travas-shadow-ti R17, CA2) | 2026-12-16 | `estacao/politicas/eventos/bateria/resultados/contornos.tsv` | f0ddce3 |
| Mutação: bateria politicas-estatico | 37 de 37 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |
| Mutação: bateria rede-nftables | 18 de 18 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |
| Mutação: bateria eventos-estatico | 8 de 8 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |
| Mutação: bateria config-travas | 5 de 5 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |
| Mutação: bateria workstation-estatico | 18 de 18 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |
| Mutação: bateria escolar | 19 de 19 mutações mortas (100%); 0 sobreviventes | pelo menos uma mutação morta por bateria (laboratorio/avaliacao-de-qualidade CA4); sem limiar de taxa | 2026-12-22 | `ferramentas/avaliacao/saida/mutacao.json` | f0ddce3 |

## ArtCraft (fidelidade)

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| ArtCraft: DOCX com o mesmo número de páginas da régua (com fontes métricas) | 67% (66 de 99 DOCX) | pelo menos 67% (aplicativos/beta-apps-artcraft CA3) | 2026-12-15 | `lab/resultados/rodada-1/layout_B.jsonl` | f0ddce3 |
| ArtCraft: DOCX com o mesmo número de páginas da régua (sem fontes métricas, linha de base) | 52% (51 de 99 DOCX) | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/layout_A.jsonl` | f0ddce3 |
| ArtCraft: WordCraft abre o corpus PNCP | 100% (152 de 152 documentos) | 100% (linha de base, aplicativos/beta-apps-artcraft CA5) | 2026-12-15 | `lab/resultados/rodada-1/office.jsonl` | f0ddce3 |
| ArtCraft: WordCraft gera PDF do corpus PNCP | 99% (151 de 152) | 99% (linha de base, aplicativos/beta-apps-artcraft CA5) | 2026-12-15 | `lab/resultados/rodada-1/office.jsonl` | f0ddce3 |
| ArtCraft: GridCraft, células com fórmula divergentes | 7 de 16893 | no máximo 7 de 16.893 (aplicativos/beta-apps-artcraft CA5) | 2026-12-15 | `lab/resultados/rodada-1/office.jsonl` | f0ddce3 |
| ArtCraft: palavras perdidas no PDF (corpus PNCP) | 0,28% (3099 de 1099345 palavras) | no máximo 0,28% (aplicativos/beta-apps-artcraft CA5) | 2026-12-15 | `lab/resultados/rodada-1/perda_texto_pdf.json` | f0ddce3 |

## Orçamento de RAM

PSS do usuário em contêiner Debian 13 arm64 com Xvfb, sem contar o Xvfb. A spec `estacao/edicoes-e-ambiente-grafico` cita LXQt entre 88 e 122 MiB; no arquivo, `lxqt` tem 37 MiB e `lxqtm` 88 MiB, e o arquivo não explica a diferença.

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| RAM em repouso, sessão xfce (PSS do usuário, média de 3 medições) | 161 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM em repouso, sessão lxqt (PSS do usuário, média de 3 medições) | 37 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM em repouso, sessão mate (PSS do usuário, média de 3 medições) | 142 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM em repouso, sessão plasma (PSS do usuário, média de 3 medições) | 463 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM em repouso, sessão lxqtm (PSS do usuário, média de 3 medições) | 88 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM com navegador, sessão xfce + firefox (PSS do usuário, 1 medição) | 1314 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM com navegador, sessão xfce + chromium (PSS do usuário, 1 medição) | 824 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM com navegador, sessão plasma + firefox (PSS do usuário, 1 medição) | 1635 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM com navegador, sessão plasma + chromium (PSS do usuário, 1 medição) | 1171 MiB | sem orçamento numérico por edição (estacao/edicoes-e-ambiente-grafico CA1 pede a medição) | 2026-12-15 | `lab/resultados/rodada-1/de.jsonl` | f0ddce3 |
| RAM do agente osquery (PSS, média de 5 amostras) | 19,9 MiB | referência para o agente Beta: até 15 MB (proposta, gestao/agente-beta R8) | 2026-12-15 | `lab/resultados/rodada-1/agentes.jsonl` | f0ddce3 |
| RAM do agente Wazuh (PSS, média de 5 amostras) | 25,6 MiB | referência para o agente Beta: até 15 MB (proposta, gestao/agente-beta R8) | 2026-12-15 | `lab/resultados/rodada-1/agentes.jsonl` | f0ddce3 |
| RAM do wordcraft-nightly aberto (0001.docx, vivo) | 297 MiB | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/gui.jsonl` | f0ddce3 |
| RAM do wordcraft-nightly aberto (0050.docx, vivo) | 283 MiB | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/gui.jsonl` | f0ddce3 |
| RAM do gridcraft-nightly aberto (0001.xlsx, vivo) | 210 MiB | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/gui.jsonl` | f0ddce3 |
| RAM do deckcraft-nightly aberto (2411-Performance_Up.pptx, vivo) | 382 MiB | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/gui.jsonl` | f0ddce3 |
| RAM do pdfcraft-nightly aberto (001.pdf, vivo) | 286 MiB | sem meta definida | 2026-12-15 | `lab/resultados/rodada-1/gui.jsonl` | f0ddce3 |

## Instalador

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| Instalador: decisão para a sonda sintética de escola de 2 GB | edição escolar, desktop lite, sugerida pelo hardware lite, base fedora-bootc, motor bootc, 0 aviso(s) (sonda sintética: escola de 2 GB) | sem golden externo definido; test_motor_e_exemplos confere que o exemplo bate com o gerador | 2026-12-21 | `estacao/instalador/decisao/exemplos/manifesto-exemplo.json` | f0ddce3 |

## Detecção

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| Detecção: RAM dos contêineres (pos ssh) | atacante 129,5MiB, identidade 50,13MiB, keycloak 593,8MiB, estacao 65,94MiB, manager 519,2MiB | sem meta definida | 2026-12-17 | `lab/deteccao/resultados/ram-pos-ssh.tsv` | f0ddce3 |
| Detecção: RAM dos contêineres (repouso) |  | sem meta definida | 2026-12-17 | `lab/deteccao/resultados/ram-repouso.tsv` | f0ddce3 |
| Detecção: ataque ssh, tempo até o alerta | primeiro alerta em 4,42 s (regra 5551, nível 10; 3 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque keycloak, tempo até o alerta | sem alerta das regras 100601 em 30s, 100602 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque varredura, tempo até o alerta | sem alerta das regras 100574 em 30s, 100575 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque binario-tmp, tempo até o alerta | primeiro alerta em 0,72 s (regra 554, nível 5; 1 alerta(s)); sem alerta das regras 100610 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque binario-home, tempo até o alerta | primeiro alerta em 0,18 s (regra 554, nível 5; 1 alerta(s)); sem alerta das regras 100610 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque sudoers, tempo até o alerta | primeiro alerta em 0,26 s (regra 100611, nível 12; 1 alerta(s)); sem alerta das regras 100565 em 30s, 554 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque usb, tempo até o alerta | sem alerta das regras 100521 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque sudo-negado, tempo até o alerta | sem alerta das regras 100531 em 30s, 5405 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque fapolicyd, tempo até o alerta | primeiro alerta em 0,63 s (regra 100510, nível 10; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada1.txt` | f0ddce3 |
| Detecção: ataque ssh, tempo até o alerta | primeiro alerta em 5,41 s (regra 5551, nível 10; 3 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque keycloak, tempo até o alerta | sem alerta das regras 100601 em 30s, 100602 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque varredura, tempo até o alerta | sem alerta das regras 100574 em 30s, 100575 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque binario-tmp, tempo até o alerta | primeiro alerta em 0,15 s (regra 100610, nível 9; 1 alerta(s)); sem alerta das regras 554 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque binario-home, tempo até o alerta | primeiro alerta em 0,30 s (regra 100610, nível 9; 1 alerta(s)); sem alerta das regras 554 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque sudoers, tempo até o alerta | primeiro alerta em 0,10 s (regra 100611, nível 12; 1 alerta(s)); sem alerta das regras 100565 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque usb, tempo até o alerta | primeiro alerta em 1,89 s (regra 100521, nível 8; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque sudo-negado, tempo até o alerta | primeiro alerta em 3,03 s (regra 100531, nível 10; 1 alerta(s)); sem alerta das regras 5405 em 30s | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque fapolicyd, tempo até o alerta | primeiro alerta em 1,03 s (regra 100510, nível 10; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada2.txt` | f0ddce3 |
| Detecção: ataque keycloak, tempo até o alerta | primeiro alerta em 2,59 s (regra 100601, nível 5; 2 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque binario-tmp, tempo até o alerta | primeiro alerta em 0,16 s (regra 100610, nível 9; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque binario-home, tempo até o alerta | primeiro alerta em 0,10 s (regra 100610, nível 9; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque sudoers, tempo até o alerta | primeiro alerta em 0,10 s (regra 100611, nível 12; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque usb, tempo até o alerta | primeiro alerta em 1,72 s (regra 100521, nível 8; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque sudo-negado, tempo até o alerta | primeiro alerta em 3,15 s (regra 100531, nível 10; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque fapolicyd, tempo até o alerta | primeiro alerta em 1,19 s (regra 100510, nível 10; 1 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |
| Detecção: ataque varredura, tempo até o alerta | primeiro alerta em 3,13 s (regra 100574, nível 4; 2 alerta(s)) | meta a ratificar (seguranca/deteccao-e-resposta CA3) | 2026-12-17 | `lab/deteccao/resultados/t3-rodada3.txt` | f0ddce3 |

## Cadeia de software

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| OpenSSF Scorecard: nota geral (linha de base) | 4.0 de 10 (Scorecard v5.7.0; 9 de 18 verificações com nota 0, 3 sem avaliação) | nota mínima ainda não definida (seguranca/cadeia-de-software-segura R16, CA10) | 2026-12-16 | `ci/cadeia/scorecard-linha-de-base.json` | f0ddce3 |

## DNS

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| DNS: agh, carga máxima (dnsperf) | 3.183 QPS, 1,59% perdidas | sem meta definida | 2026-12-16 | `lab/dns/dns/results/perf-agh-max.txt` | f0ddce3 |
| DNS: agh-semlog, carga máxima (dnsperf) | 5.849 QPS, 1,13% perdidas | sem meta definida | 2026-12-16 | `lab/dns/dns/results/perf-agh-semlog-max.txt` | f0ddce3 |
| DNS: blocky, carga máxima (dnsperf) | 48.327 QPS, 0,18% perdidas | sem meta definida | 2026-12-15 | `lab/dns/dns/results/perf-blocky-max.txt` | f0ddce3 |
| DNS: pdns-rpz, carga máxima (dnsperf) | 130.397 QPS, 0,01% perdidas | sem meta definida | 2026-12-16 | `lab/dns/dns/results/perf-pdns-rpz-max.txt` | f0ddce3 |
| DNS: pihole, carga máxima (dnsperf) | 20.311 QPS, 0,52% perdidas | sem meta definida | 2026-12-16 | `lab/dns/dns/results/perf-pihole-max.txt` | f0ddce3 |
| DNS: technitium, carga máxima (dnsperf) | 29.282 QPS, 0,00% perdidas | sem meta definida | 2026-12-16 | `lab/dns/dns/results/perf-technitium-max.txt` | f0ddce3 |
| DNS: unbound-rpz, carga máxima (dnsperf) | 162.178 QPS, 0,06% perdidas | sem meta definida | 2026-12-15 | `lab/dns/dns/results/perf-unbound-rpz-max.txt` | f0ddce3 |

## Compatibilidade Windows

| Métrica | Valor | Meta (fonte) | Data | Origem | Versão |
|---|---|---|---|---|---|
| Compatibilidade Windows: 8 programas, resultado do Wine | inconclusivo_ambiente: 7; nao_baixado: 1 (inconclusivo_ambiente = o Wine não iniciou no ambiente do teste) | sem meta definida | 2026-12-16 | `lab/wine/resultados/rodada-1.jsonl` | f0ddce3 |

