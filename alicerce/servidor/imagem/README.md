# alicerce/servidor/imagem

Imagem do servidor da Estação Beta: sistema-base sem área de trabalho, com Docker e Swarm, firewall nftables, SSH só por chave, auditd, fail2ban local, chrony, restic e agente Wazuh 5. Spec: [servidores/imagem-do-servidor](../../../docs/specs/servidores/imagem-do-servidor/spec.md). Medições, achados e limites: [ESTUDO.md](ESTUDO.md).

## Estrutura
- `comum/rootfs/`: camada comum às três bases (firewall, sshd, auditd, sysctl, fail2ban, sudoers, backup, `verificar-servidor`, `endurecer-cis`).
- `fedora-bootc/Containerfile`: Fedora bootc 43, imagem bootc (atualização atômica). Construída e verificada.
- `alma-bootc/Containerfile`: AlmaLinux 10 bootc. **Escrita e não construída** (T7).
- `debian/Containerfile`: Debian 13, rootfs OCI com systemd (não é bootc). Tem os alvos `servidor` e `varredura` (mais OpenSCAP e conteúdo SSG 0.1.83 conferido por SHA-512).
- `construir.sh`, `provar.sh`, `varrer-scap.sh`, `varrer-auditd.sh`, `compor-p.sh`, `resumir-scap.py`, `testar.sh`.
- `composicao-p/main.tf`: raiz de laboratório que aplica os módulos `aplicacao` e `dns-filtro`.
- `resultados/`: saída das provas (versionada). `saida/`: logs de build (não versionado).

## Construir
```
./construir.sh                          # debian e fedora-bootc (linux/arm64)
./construir.sh debian
ALVO=varredura ./construir.sh debian    # com OpenSCAP
PLATAFORMA=linux/amd64/v2 ./construir.sh fedora-bootc
```
O último passo de cada Containerfile roda `verificar-servidor`. Nas bases bootc roda também `bootc container lint`. Variáveis: `PLATAFORMA`, `ROTULO`, `PREFIXO` (`beta-servidor`), `MOTOR`, `ALVO`, `SEM_CACHE`.

## Provar (contêiner com systemd, privilegiado)
```
./provar.sh debian                 # SSH, firewall, Docker/Swarm, fail2ban. Saída: resultados/prova-debian.txt
./varrer-scap.sh base              # CIS, modo contêiner
MAQUINA=1 ./varrer-scap.sh base    # CIS, sem o marcador /.dockerenv (avalia as regras de máquina)
./varrer-auditd.sh                 # o kernel aceita as regras do auditd (contêiner --pid=host, só roda sem regras na VM)
./compor-p.sh debian               # módulos aplicacao e dns-filtro e a RAM do papel P (precisa de beta-dokploy-nucleo:v0.31.12, de alicerce/servidor/poc/nucleo/construir-nucleo.sh, e baixa opentofu, registry, postgres e blocky)
```
Os contêineres se chamam `beta-servidor-*`, a rede `beta-servidor-rede`. Nada é apagado: o servidor é parado no fim, os clientes usam `--rm`. Cada versão da imagem cria um contêiner e um volume novos (o id da imagem entra no nome).

## Resultados
CIS Nível 1 Servidor: nota 98,33 em contêiner e 93,65 em modo máquina. Composição P: 0 falhas, 0,4 a 0,8 GiB de RAM parada. Classificação dos itens reprovados, RAM e limites no [ESTUDO.md](ESTUDO.md). Não verificado: Alma, CIS em VM completa, `auditd` ativo, `bootc install`, ISO e PXE.

## Verificar
`testar.sh` (sem rede, sem Docker) confere sintaxe, base por digest, ausência de desktop, regras do firewall e do SSH, ausência de chave e de caminho absoluto, e que os resultados registrados estão sem falha. `BETA_COM_DOCKER=1 sh testar.sh` roda também `verificar-servidor` nas imagens construídas. Roda por `make test-alicerce`.

## Contrato com o provisionamento
A imagem só funciona em produção depois que o provisionamento grava, em `/etc/beta/`: `rede-gestao.nft` (rede de gestão e nós do cluster), `/etc/ssh/authorized_keys.d/beta-admin` (chave pública), `wazuh-gerenciador` (liga o agente), `restic.env` e `backup-caminhos` (liga o backup). O contrato dono desses campos é de `gestao/configuracao-como-codigo` e `estacao/instalador-e-provisionamento` (T8).

## Instalação
Descrita em [plan.md](../../../docs/specs/servidores/imagem-do-servidor/plan.md), seção 4. O pendrive é de outra frente (T11).
