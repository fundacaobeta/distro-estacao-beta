# Tarefas — servidores/imagem-do-servidor

## Fase 0: prova de conceito (feita em 17/12/2026, contêiner arm64)
- [x] T1 Camada comum e verificador `verificar-servidor`, com Containerfile Debian 13 e Fedora bootc 43 por digest. Resultado: build das duas passa o verificador; a Fedora passa também `bootc container lint` (`alicerce/servidor/imagem/`).
- [x] T2 Provar em contêiner com systemd: Docker com Swarm, nftables com a regra da rede de gestão, SSH só por chave, fail2ban. Resultado: `resultados/prova-debian.txt` (CA2, CA3).
- [x] T3 Provar que o kernel aceita as regras do auditd. Resultado: 33 de 33 (`resultados/auditd-debian.txt`, CA4). O `auditd` em si não roda em contêiner.
- [x] T4 OpenSCAP com o perfil CIS Nível 1 Servidor do Debian 13, em dois modos. Resultado: nota 98,33 em contêiner e 93,65 em modo máquina, 1 e 5 itens reprovados, cada um classificado em `ESTUDO.md` §2 (CA5). Correções baratas gravadas em `endurecer-cis` (`/dev/shm` no fstab, logs em 0640), **ainda sem nova varredura** (T10).
- [x] T5 Composição do porte P: módulos `aplicacao` e `dns-filtro` sobre a imagem, com a RAM do papel P. Resultado: `resultados/composicao-p-debian.txt`, 0 falhas, RAM parada de 381 a 801 MiB em duas rodadas (CA6, `alicerce/servidor/imagem/ESTUDO.md` §3).
- [x] T6 Estático: `alicerce/servidor/imagem/testar.sh`, ligado ao `make test-alicerce` (CA8).

## Fase 1: bases e decisão
- [ ] T7 Construir e provar a imagem AlmaLinux 10 bootc (`alma-bootc/Containerfile`, escrito e não construído). Resultado: o mesmo `testar.sh` e o mesmo `provar.sh` passam em Alma. Conferir o repositório Docker CE para el10 e o EPEL 10 (fail2ban, restic).
- [ ] T8 Pedir à spec dona `gestao/configuracao-como-codigo` os campos do tenant `rede_gestao_v4`, `rede_gestao_v6` e `rede_cluster_v4`, e ao `estacao/instalador-e-provisionamento` o perfil de uso "servidor" (grava `/etc/beta/*`). Resultado: contrato definido uma vez, no dono.
- [ ] T9 Filtrar as portas publicadas pelo Docker (Traefik 80/443, Blocky 53): regras em `DOCKER-USER` ou cadeia `forward` na tabela da Beta, só para as redes do tenant. Resultado: porta publicada some para fora da rede permitida, com teste em contêiner.
- [ ] T10 Rodar o CIS na imagem em **VM completa** (sem o marcador de contêiner) e no perfil RHEL 10 para as bases RPM. Resultado: nota real e itens reprovados, com a lista de exceções justificadas.
- [ ] T11 `[humano]` Tarefa para a frente do pendrive (`laboratorio/pendrives-de-teste`): item "servidor" no manifesto `beta.pendrive/v2` que carrega a imagem como `oci-archive`, roda `bootc install to-disk` e grava `/etc/beta/*`. Entradas: referência da imagem por digest, rede de gestão, chave SSH da gestão. A imagem do servidor não depende do formato do pendrive.
- [ ] T12 `[humano]` Em VM completa ou máquina real: boot, `auditd` ativo com `-e 2`, `bootc upgrade` e `bootc rollback`, Secure Boot, tempo de instalação por pendrive (CA9). Hardware mínimo do porte P (`servidores/servidor-de-aplicacao`, CA10).
- [ ] T13 Espelhar no Zot do tenant os repositórios de build (Wazuh, Docker CE) e o conteúdo SSG, para o build não depender de rede externa.

## Fase 2: instalação
- [ ] T14 ISO instalável com `bootc-image-builder --type anaconda-iso` e kickstart que grava `/etc/beta`. Resultado: ISO instala numa VM de teste.
- [ ] T15 Instalação por PXE: ambiente vivo que baixa a imagem do Zot e roda `bootc install to-disk` (depende de `servidores/servicos-de-base` T8 e T9). Resultado: duas VMs recebem papéis diferentes pelo `tenant.yaml`.
- [ ] T16 Debian: disco a partir do rootfs OCI (mkosi ou live-build), só se o dono escolher Debian como contingência.

- [ ] T19 Repetir a varredura CIS (`varrer-scap.sh`, contêiner e `MAQUINA=1`) depois de reconstruir o alvo `varredura` com as correções de `endurecer-cis`, e registrar se `dev/shm` e `permissions_local_var_log` passaram. Resultado: `resultados/scap-debian-*.txt` novos.
- [ ] T20 Medir a RAM do papel P com pico de deploy e com o Keycloak (identidade) na mesma máquina, e repetir a composição em máquina real (CA10). Resultado: tabela do plano, seção 2, com número medido em vez de soma.
- [ ] T21 Pedir à spec `servidores/dns-e-filtragem` que registre o comportamento do Blocky com domínios de uso especial (`.test` devolve NXDOMAIN) e o domínio padrão das zonas internas do tenant.

## Fase 3: decisões
- [ ] T17 `[humano]` O dono decide a base do servidor (pergunta 1) e se mantém o `sudo` sem senha da conta de gestão (pergunta 2).
- [ ] T18 Registrar a decisão como ADR em `docs/adr/servidores/` e acertar esta spec e `estacao/base-da-distro`.
