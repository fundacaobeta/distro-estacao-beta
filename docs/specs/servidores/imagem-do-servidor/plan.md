# Plano — servidores/imagem-do-servidor

## 1. Arquitetura

Uma imagem de servidor, três construções (Fedora bootc 43, AlmaLinux 10 bootc, Debian 13) sobre a mesma **camada comum** (`alicerce/servidor/imagem/comum/rootfs/`) e o mesmo **verificador** (`verificar-servidor`). O papel do nó (identidade, aplicação, Workspace, DNS, detecção, gestão) não está na imagem: o tenant aplica os módulos OpenTofu de `alicerce/infra/modulos/` sobre o Docker do nó.

```
imagem do servidor (bootc ou rootfs OCI)
├── systemd, multi-user.target, sem desktop
├── Docker Engine + Swarm (Dokploy, módulos OpenTofu)
├── beta-nftables.service  ── tabela inet beta_servidor (SSH só da rede de gestão; Swarm só dos nós)
├── sshd (só chave, grupo beta-gestao)  + fail2ban local (nftables)
├── auditd (regras imutáveis)  + chrony  + restic (timer, ativo só com /etc/beta/restic.env)
├── agente Wazuh 5 (ativo só com /etc/beta/wazuh-gerenciador)
└── /etc/beta/*  ← escrito pelo provisionamento: rede-gestao.nft, restic.env, backup-caminhos, wazuh-gerenciador
```

### 1.1 Escolha da base

| Critério | Fedora bootc 43 | AlmaLinux 10 bootc | Debian 13 |
|---|---|---|---|
| Atualização atômica e rollback | sim | sim | não (rootfs OCI). bootc em Debian é experimental (`estacao/base-e-build` §5) |
| Suporte | cerca de 13 meses por versão | 10 anos (RHEL 10) | 5 anos (LTS) |
| Docker Engine | `moby-engine` da própria distro | Docker CE do repositório oficial (não há moby) | `docker.io` da própria distro |
| Conteúdo CIS do SSG | `ssg-fedora` não tem perfil CIS | `ssg-rhel10`/`almalinux10` com CIS Nível 1 Servidor | `ssg-debian13` com CIS Nível 1 Servidor (só na versão 0.1.83 do SSG; o pacote do Debian 13 traz Debian 11 e 12) |
| Estado no laboratório | construída, verificador e `bootc container lint` passam | Containerfile escrito, **não construído** | construída e provada em contêiner com systemd |

**Recomendação:** AlmaLinux 10 bootc para produção do servidor, pelo suporte longo e pelo CIS pronto; Fedora bootc como base de desenvolvimento e de CI enquanto o laboratório de Betim (`estacao/base-da-distro`) não decidir. Fedora não serve de base de produção do servidor por durar cerca de um ano por versão, o que não casa com o ciclo semestral com LTS de 5 anos da pergunta 6 de `servidores/servidor-de-aplicacao`. Debian fica como alternativa de contingência (sem atualização atômica). A decisão é do dono; a escolha de ferramentas de imagem não muda a camada comum.

### 1.2 Docker e não Podman

O Dokploy usa Docker Swarm (`docker service`, rede overlay, secrets). O Podman não tem Swarm. A imagem usa Docker Engine. Podman continua nas estações (`estacao/*`).

### 1.3 Firewall

`/etc/beta/servidor.nft` cria a tabela `inet beta_servidor` com a cadeia `entrada` em `policy drop`. Só o SSH (22) abre, e só para `@gestao4` e `@gestao6`, definidos em `/etc/beta/rede-gestao.nft`, que o tenant substitui. As portas do Swarm (2377, 7946, 4789) abrem só para `@cluster4`.

- O arquivo recria só a própria tabela. Ele nunca usa `flush ruleset`, que apagaria as tabelas do Docker.
- O padrão da imagem é fechado: a rede de gestão é `127.0.0.0/8`. Um servidor recém-instalado sem configuração do tenant só aceita SSH do próprio host.
- Portas **publicadas pelo Docker** (Traefik em 80 e 443, Blocky em 53) passam por DNAT e pela cadeia `forward`, não pela `entrada`. A tabela da Beta não as filtra. Restringi-las pede regras em `DOCKER-USER` ou uma cadeia `forward` na tabela da Beta (T9).

### 1.4 Atualização

- Bases bootc: `bootc upgrade` numa janela, com rollback pelo `bootc rollback`. O `bootc-fetch-apply-updates.timer` fica **desligado** (ele reinicia sozinho). A atualização entra pelo pipeline da Beta e pelo espelho local do tenant (`servidores/servicos-de-base`).
- Debian: `unattended-upgrades` só com o repositório de segurança e sem reinício automático. Não é atômico.
- O Dokploy atualiza pelo módulo OpenTofu com imagem por digest (`servidores/dokploy-nucleo-compilado-pela-beta`), nunca pelo painel.

### 1.5 Backup

O `restic` está na imagem e o timer `beta-backup.timer` só roda se o provisionamento gravar `/etc/beta/restic.env` (repositório e arquivo de senha) e `/etc/beta/backup-caminhos`. A política 3-2-1, os volumes dos apps e o dump do Postgres do Dokploy são do módulo `backup` (`servidores/servidor-de-aplicacao` R8).

## 2. Papéis por porte e dimensionamento

Cada número abaixo é uma **RAM medida em PoC** (fonte na coluna) acrescida de margem. Medidas em arm64, Docker Desktop de 7,7 GiB, **sem carga real do órgão**. Somar papéis medidos separadamente não substitui medir juntos: só a composição Aplicação + DNS foi medida na mesma máquina (seção 3).

| Papel | Componentes | RAM medida (parado) | Fonte | Mínimo proposto por nó |
|---|---|---|---|---|
| Identidade | Samba AD DC, Keycloak | Samba 278 MiB; Keycloak 682 MiB em `start-dev` com H2 (modo produção com Postgres **não medido**) | `alicerce/identidade/laboratorio-ad/ESTUDO.md` | 2 vCPU, 4 GiB (no M e no G, dois nós por réplica) |
| Aplicação | Dokploy núcleo, Postgres, Traefik, registry, oauth2-proxy, apps do órgão | 360 a 440 MiB parado, 590 MiB no pico de um deploy. Apps do órgão **não medidos** | `alicerce/servidor/poc/ESTUDO.md` §6 | 4 vCPU, 8 GiB mais o que os apps pedirem |
| Workspace | Stalwart, Nextcloud, Jitsi, Postgres, Valkey, ClamAV | 1,6 a 1,8 GiB sem Keycloak (2 caixas de teste). M com 500 caixas: 2,9 a 4,7 GiB, **parte suposta** | `alicerce/workspace/poc/ESTUDO.md` | P: 4 GiB; M: 8 GiB; 4 vCPU |
| DNS | Blocky, Unbound | Blocky cerca de 100 MiB com a lista carregada; plano de DNS pede 2 vCPU e 2 GiB por nó | `docs/specs/servidores/dns-e-filtragem/plan.md` | 2 vCPU, 2 GiB, dois nós no M e no G |
| Detecção | Wazuh 5 (indexador, manager, painel) | 3,5 GiB com 1 agente e heap do indexador de 1,5 GiB (com 1 GiB estourou). 2,1 GiB só no arranjo reduzido (heap de 768 MiB, detectores desligados, API parada), que não serve de base para compra. Detector de vulnerabilidades desligado (enchia 8,7 GB em 40 min) | `docs/adr/seguranca/wazuh-5-agpl.md`, `lab/deteccao/ESTUDO.md` | P: sem nó local, SIEM no consórcio (`seguranca/deteccao-e-resposta` R3). M: 4 vCPU, 8 GiB e 200 GB; G: 16 GiB |
| Gestão | Fleet sem `ee/`, MySQL, Valkey | Fleet 340 a 400 MiB para 7 mil agentes; MySQL com buffer pool de 1 a 2 GiB | `alicerce/control/poc/ESTUDO.md` | 4 vCPU, 6 GiB |

Composição por porte:

```mermaid
flowchart LR
  IMG["Mesma imagem do servidor"] --> P
  IMG --> MG
  subgraph P["Porte P: um nó, até 100 PCs"]
    P1["Identidade, aplicação, DNS e gestão"]
    P2["Workspace, só se contratado"]
  end
  subgraph MG["Portes M e G: um papel por máquina"]
    M1["Identidade e DNS: dois nós"]
    M2["Aplicação: Swarm, um ou mais nós"]
    M3["Detecção: indexador em disco dedicado"]
  end
  P -->|"agente Wazuh"| CONS["Manager do consórcio"]
```

**Porte P (um nó, até 100 PCs).** Identidade, aplicação, DNS e gestão no mesmo nó; Workspace só se contratado. A detecção do P é o agente Wazuh nas máquinas, enviando ao manager do consórcio (`seguranca/deteccao-e-resposta` R3, `seguranca/wazuh-5-agpl`); não há indexador no nó P.

| Composição no P | Soma estimada | Mínimo recomendado |
|---|---|---|
| Identidade + aplicação + DNS + gestão | cerca de 3,0 GiB mais o sistema | 8 GiB, 4 vCPU, 200 GB |
| Acima mais Workspace | cerca de 4,8 GiB | 12 GiB |

A soma é **estimativa**: Keycloak 0,7 + Samba 0,3 + Dokploy 0,45 + Blocky/Unbound 0,2 + Fleet e MySQL 1,0 a 1,4 + sistema (seção 3). O hardware mínimo do P depende de medição em máquina real (`servidores/servidor-de-aplicacao`, CA10) e continua aberto.

**Portes M e G.** Papéis em máquinas separadas (VM ou física), todas com a mesma imagem. Identidade e DNS em dois nós. Swarm só no papel Aplicação (pode ter vários nós; a imagem libera as portas do Swarm só para `@cluster4`). A detecção fica fora da rede de produção, com o indexador em disco dedicado.

## 3. Prova de composição do porte P

Feita em contêiner com systemd e Docker da imagem Debian (`compor-p.sh`, `resultados/composicao-p-debian.txt`, 0 falhas). O Dokploy núcleo (Postgres, Traefik, registry) e o `dns-filtro` (Blocky na frente do Unbound) sobem pelos módulos OpenTofu `aplicacao` e `dns-filtro`. O painel responde HTTP 200, o domínio bloqueado devolve `0.0.0.0` e o permitido resolve pelo Unbound.

**RAM parada (sem apps do órgão e sem tráfego):** 381 MiB na rodada final e 801 MiB numa rodada anterior da mesma composição. Use a faixa de **0,4 a 0,8 GiB** para Aplicação + DNS + sistema. Fica de fora desse número o pico de um deploy (590 MiB só do núcleo na PoC do Dokploy) e todos os demais papéis. O sistema sozinho (systemd, Docker, Swarm, fail2ban, chrony) ocupa cerca de 166 MiB. Detalhes e limites: `alicerce/servidor/imagem/ESTUDO.md` §3.

O módulo `aplicacao` rodou sem Keycloak (`oidc = null`): o oauth2-proxy não sobe e o painel não tem acesso externo, que é o comportamento do módulo. O Blocky devolve NXDOMAIN para domínios de uso especial como `.test`, então a prova usa `.lab` (T21).

## 4. Instalação

Instalação e provisionamento (pendrive nos portes P e M pequeno; PXE nos portes M e G):

```mermaid
sequenceDiagram
  participant O as Pessoa da TI
  participant B as Boot: pendrive ou PXE
  participant V as Ambiente vivo
  participant S as Servidor
  O->>B: inicia a máquina
  B->>V: sobe o ambiente vivo
  V->>V: confere o hash do manifesto beta.pendrive/v2
  V->>S: bootc install to-disk
  V->>S: grava /etc/beta do tenant
  S->>S: docker swarm init
  S->>S: módulos OpenTofu do papel
```

1. **Imagem para o disco, bases bootc.** `bootc install to-disk --source-imgref <ref> /dev/sdX` (ou `bootc install to-existing-root`), executado de dentro da própria imagem (`podman run --rm --privileged --pid=host -v /dev:/dev -v /var/lib/containers:/var/lib/containers <imagem> bootc install to-disk ...`). O `--root-ssh-authorized-keys` não serve aqui, porque o root não entra por SSH: a chave do `beta-admin` entra pelo provisionamento em `/etc/ssh/authorized_keys.d/beta-admin`. Argumentos do kernel (por exemplo `apparmor=1 security=apparmor` no Debian) entram em `/usr/lib/bootc/kargs.d/`.
2. **Pendrive universal** (portes P e M pequeno, máquina física ou VM com disco virtual). O pendrive sobe um ambiente vivo que traz a imagem como arquivo OCI (`containers-storage` ou `oci-archive`), confere o hash do manifesto `beta.pendrive/v2`, escolhe o perfil de uso "servidor" (`estacao/instalador-e-provisionamento`), roda o passo 1 e grava a configuração do tenant em `/etc/beta`. **Não implementado aqui.** A tarefa para a frente do pendrive é T11.
3. **ISO.** Para quem não usa pendrive: `bootc-image-builder --type anaconda-iso` gera uma ISO instalável com a mesma imagem e um kickstart que grava `/etc/beta`. Não executado nesta rodada.
4. **PXE (portes M e G).** O `servicos-de-base` serve iPXE e HTTP boot (T8). O boot de rede sobe o mesmo ambiente vivo do passo 2, baixa a imagem do espelho OCI do tenant (Zot) e roda `bootc install to-disk`. Cada máquina recebe o papel pelo `tenant.yaml`.
5. **Debian (contingência).** Sem bootc, a imagem vira disco por `mkosi` ou `live-build` a partir do rootfs OCI (kernel, initramfs e carregador entram nessa etapa). Não executado.
6. **Depois do disco.** O provisionamento grava `rede-gestao.nft`, a chave SSH da gestão, `wazuh-gerenciador` e `restic.env`, executa `docker swarm init` (P e nó de aplicação do M e G) e aplica os módulos OpenTofu do papel.

## 5. Riscos

| Risco | Efeito | Mitigação |
|---|---|---|
| O `auditd` não roda em contêiner | A prova de auditoria em contêiner só mostra que o kernel aceita as regras (33 de 33) | Prova em VM completa (T12) |
| A varredura CIS em contêiner marca muitas regras como `notapplicable` | A nota de 98,33 é otimista. Em modo máquina é 93,65 | Varredura em VM completa (T10) e leitura da nota com os dois modos registrados |
| O Docker publica portas fora da tabela da Beta | Traefik e Blocky ficam abertos em todas as interfaces | T9 |
| Fedora dura cerca de 13 meses | Sem suporte em produção | Recomendação de base AlmaLinux 10 |
| Repositório do Wazuh e do Docker CE são externos | Dependência de rede no build | Espelhar no Zot do tenant (T13) |
| Sem Secure Boot e sem cifra de disco | Disco roubado expõe segredos | Fora de escopo; exige decisão de custódia (`seguranca/*`) |
