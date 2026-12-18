# Estudo: imagem do servidor

Medições e limites da imagem descrita em [servidores/imagem-do-servidor](../../../docs/specs/servidores/imagem-do-servidor/spec.md). Ambiente: macOS arm64, Docker Desktop (7,7 GiB), imagens `linux/arm64`, 17 e 18/12/2026. Todos os números vêm de contêiner com systemd, sem carga real do órgão.

## 1. O que foi provado

| Item | Resultado | Evidência |
|---|---|---|
| Build Debian 13 e Fedora bootc 43 | O verificador estático passa nas duas. Na Fedora, `bootc container lint` passa também. | `saida/*.log` (não versionado), `provar.sh` |
| Docker, Swarm, nftables, SSH só por chave, fail2ban | Todos os testes passam em Debian e Fedora bootc. Uma chave da rede de gestão entra e usa `sudo`. Root, senha e chave desconhecida são recusados. O fail2ban baniu o cliente depois de falhas seguidas. | `resultados/prova-debian.txt`, `resultados/prova-fedora-bootc.txt` |
| Tabela da Beta depois do Docker | Continua carregada com `policy drop`. | mesmos arquivos |
| auditd | O kernel aceitou 33 de 33 regras. O serviço `auditd` não roda em contêiner. | `resultados/auditd-debian.txt` |
| CIS Nível 1 Servidor, Debian 13 | Ver seção 2. | `resultados/scap-debian-base*.txt` |
| Composição P | Dokploy núcleo e Blocky com Unbound sobem na imagem Debian. Ver seção 3. | `resultados/composicao-p-debian.txt` |

## 2. CIS (OpenSCAP 1.4.2, conteúdo SSG 0.1.83, perfil `cis_level1_server`)

| Modo | Nota OpenSCAP | Aprovadas entre as avaliadas | Reprovadas |
|---|---|---|---|
| Contêiner (regras de máquina ficam `notapplicable`) | 98,33 | 99,4% (159 de 160) | 1 |
| Máquina (`MAQUINA=1` renomeia `/.dockerenv`) | 93,65 | 97,1% (167 de 172) | 5 |

A nota é o `score` padrão do OpenSCAP. As regras `notselected` (376) e `notapplicable` (254 a 266) ficam fora da conta. A nota **não** é a de uma VM completa: sem kernel, bootloader, partições e `auditd` reais, parte das regras não é avaliada (T10).

| Regra reprovada | Grupo | Causa e destino |
|---|---|---|
| `mount_option_dev_shm_nodev`, `_noexec`, `_nosuid` | Corrigida na imagem (não reverificada) | O `/dev/shm` do contêiner é do Docker. A imagem já tinha o drop-in `dev-shm.mount.d/10-beta.conf`. Faltava a linha no `/etc/fstab`, que o perfil procura. `endurecer-cis` agora a grava. **Não reconstruí a imagem nem repeti a varredura**, por isso o efeito só se confirma na próxima varredura (T10). |
| `permissions_local_var_log` | Corrigida na imagem, parcial (não reverificada) | Reprovou só com o systemd rodando. Num contêiner recém-criado, sem systemd, passa. Com systemd, o único arquivo fora do padrão que achei foi `unattended-upgrades-shutdown.log` em 0644, criado no desligamento. Os diretórios `journal` (2755) e o `system.journal` com ACL são do systemd. A regra exata do SSG não foi aberta, então a causa **não está confirmada**. Adicionei um `tmpfiles.d` que põe esses logs em 0640. |
| `grub2_enable_apparmor` | Decisão do dono | Exige `apparmor=1 security=apparmor` na linha do kernel. Não existe numa imagem de contêiner. Só se aplica à base Debian com disco. Nas bases bootc o equivalente é o SELinux (Fedora, Alma) ou o arquivo em `/usr/lib/bootc/kargs.d/`. Depende da escolha da base (pergunta 1 da spec). |

Grupo "não se aplica a contêiner": as 266 regras que o modo contêiner marcou `notapplicable` (partições, bootloader, kernel). A varredura em modo máquina reavalia parte delas e acrescenta as quatro reprovações de `dev/shm` e GRUB à tabela acima. Elas só existem num sistema com disco, por isso a nota real do servidor depende da VM completa (T10).

## 3. Composição do porte P

`compor-p.sh debian` roda na imagem `beta-servidor/debian:base` (e345f821). Passos: sobe o systemd, o Docker e o Swarm; guarda o Dokploy núcleo (`poc/nucleo/construir-nucleo.sh`, tag v0.31.12, sem `proprietary`, varredura limpa) num registry local por digest; aplica `alicerce/infra/modulos/aplicacao` e `dns-filtro` com OpenTofu 1.13 (`composicao-p/main.tf`, `oidc = null`); consulta o Blocky.

Resultado (`resultados/composicao-p-debian.txt`, 0 falhas): serviços `dokploy` e `dokploy-postgres` em 1/1; Traefik, registry do módulo, Blocky e Unbound no ar; o painel responde HTTP 200 em `settings.health`; `bloqueado.beta.lab` responde `0.0.0.0` e `permitido.beta.lab` responde `192.0.2.10` pelo Unbound.

### RAM do papel P parado

| Medida | Valor | Observação |
|---|---|---|
| Servidor inteiro (`docker stats` do contêiner, usado menos cache), rodada final, 90 s depois do `apply` | **381 MiB** (3 amostras: 380, 382, 381) | Sistema, Docker, Swarm, Dokploy, Postgres, Traefik, Blocky, Unbound, 2 registries e 1 serviço de teste. Os serviços tinham 30 s de vida quando o repouso começou. |
| Mesma composição, rodada anterior (mesmos módulos, Dokploy 225 MiB e Traefik 140 MiB no fim) | **801 MiB** (3 amostras: 803, 802, 801) | Rodada interrompida por um erro de DNS do teste, registrada só nesta tabela (o arquivo foi sobrescrito pela rodada final). |
| Por serviço, rodada final | Dokploy 115, Postgres 32, Traefik 24, Blocky 7, Unbound 9, registries 5 + 7, serviço de teste 4 MiB | `docker stats` |
| Processos do sistema (PSS) | dockerd 104, containerd 40, fail2ban 18, sshd 3, chronyd 1 MiB | `/proc/<pid>/smaps_rollup` |
| Sistema sem papéis (prova anterior, só Swarm e `registry:2`) | cerca de 166 MiB | `resultados/prova-debian.txt` |

**Leitura.** As duas rodadas diferem em um fator de 2 com os mesmos módulos. A diferença está no Dokploy e no Traefik, que crescem depois do primeiro minuto (o Node coleta lixo quando quer). O valor honesto para dimensionar é **entre 0,4 e 0,8 GiB parado, sem aplicativos do órgão e sem tráfego**. Concorda com o que a PoC do Dokploy mediu (360 a 440 MiB parado, `alicerce/servidor/poc/ESTUDO.md` §6). Não há medição de pico de deploy nesta composição. O limite do contêiner de prova apareceu como 4 GiB porque o contêiner já existia de uma rodada anterior com `MEM=4g`; a variável `MEM` só vale na criação.

Para a **RAM total do P** com todos os papéis, somam-se as medições das PoCs separadas (plano, seção 2). Só Aplicação e DNS foram medidos juntos.

### Achados que mudam o desenho

1. **O Blocky devolve NXDOMAIN para domínios de uso especial** (`.test`, `.example`, `.invalid`), mesmo com registro local no Unbound. Zonas internas do tenant em `.test` não resolvem. Use um domínio real do órgão ou `.lab`. Quem decide o padrão é `servidores/dns-e-filtragem` (nesta prova só troquei o nome de teste).
2. No Debian 13 o `dockerd` fica em `/usr/sbin`, não em `/usr/bin`. O drop-in da prova estava errado (corrigido em `compor-p.sh`).
3. O módulo `aplicacao` com `exigir_digest = true` aceita o Dokploy do registry local por digest. O digest da prova foi `sha256:9fcbcd77...`.

## 4. Limites (não verificado)

- Alma Linux 10 bootc: Containerfile escrito, **não construído** (T7).
- CIS em VM completa e perfil RHEL 10 para as bases RPM (T10).
- `auditd` ativo com `-e 2`, `bootc upgrade` e `bootc rollback`, Secure Boot, tempo de instalação (T12, `[humano]`).
- `bootc install to-disk`, ISO e PXE: só descritos (plano, seção 4). Nenhum foi executado.
- Portas publicadas pelo Docker fora da tabela da Beta (T9).
- Dokploy sem Keycloak (`oidc = null`). Identidade, Workspace, detecção e gestão não entraram na composição.
- Licenças: Docker (`docker.io` Apache-2.0), nftables, fail2ban, chrony, restic, OpenSCAP e SSG (BSD-3 e GPL) são software livre conhecido. Wazuh 5 (agente): GPLv2, **não conferi o arquivo LICENSE do repositório nesta rodada**. Blocky (Apache-2.0), Unbound (BSD) e Dokploy núcleo (Apache-2.0) vêm dos ADRs e módulos já conferidos.

## 5. Máquina de prova

Imagens: `beta-servidor/debian:base`, `beta-servidor/debian-varredura:base`, `beta-servidor/fedora-bootc:base`. Volumes `beta-servidor-docker-*` guardam o `/var/lib/docker` interno de cada servidor de prova. Estado do OpenTofu em `/tmp/beta-servidor/estado`, fora do repositório. O `.terraform.lock.hcl` de `composicao-p/` fica versionado para fixar os provedores.
