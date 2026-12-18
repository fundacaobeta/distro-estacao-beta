# Spec servidores/imagem-do-servidor — Imagem do servidor (sistema-base, endurecimento e papéis por porte)

## 1. Contexto

Os papéis da edição servidor já foram provados em contêiner, cada um numa prova de conceito própria: identidade (Keycloak e Samba AD, `alicerce/identidade/laboratorio-ad`), aplicação (Dokploy só com o núcleo Apache-2.0 e oauth2-proxy, `alicerce/servidor/poc`), Workspace (`alicerce/workspace/poc`), detecção (Wazuh 5, `lab/deteccao/wazuh5`), DNS com filtro (Blocky, `servidores/dns-e-filtragem`) e gestão (Fleet sem `ee/`, `alicerce/control/poc`). Falta o sistema-base onde tudo isso roda, igual em máquina física e em VM de qualquer hipervisor (`servidores/hipervisor-neutro`).

A preferência do produto é a imagem imutável gerada por CI, com atualização atômica e rollback (`estacao/imutavel-preferido`). A base final da distro sai do laboratório (`estacao/base-da-distro`, ainda Proposto). Esta spec define o que a imagem do servidor contém e garante, e deixa a escolha da base para o mesmo laboratório.

## 2. Objetivo

Uma imagem única de servidor, sem área de trabalho, que sobe em qualquer porte com Docker e Swarm prontos, firewall que só aceita SSH da rede de gestão, SSH só por chave, auditoria, relógio, detecção local, backup e atualização controlada. O papel (identidade, aplicação, Workspace, DNS, detecção, gestão) não muda a imagem: vem da configuração do tenant.

## 3. Requisitos

- **R1. Base.** Mesma família imutável das estações (bootc), em variante servidor, sem componente de área de trabalho. Enquanto a base da distro não for decidida, a imagem é construída em Fedora bootc (candidata), AlmaLinux 10 bootc (candidata) e Debian 13 (rootfs OCI, sem atualização atômica), com a mesma camada comum e o mesmo verificador.
- **R2. Pacotes.** Docker Engine com Swarm (o Dokploy exige Swarm, que o Podman não tem), agente Wazuh 5, fail2ban só local, nftables, chrony, restic e atualização automática (`unattended-upgrades` no Debian, `bootc upgrade` nas bases bootc).
- **R3. SSH.** Só chave, sem senha, sem login de root, só para o grupo `beta-gestao`, e só a partir da rede de gestão do tenant. A conta de gestão não tem senha. A imagem não contém nenhuma chave.
- **R4. Firewall.** Tabela nftables própria da Beta com política de entrada `drop`. A única porta de entrada do host é o SSH, aberto só para a rede de gestão. As portas do Swarm abrem só para os nós do cluster (portes M e G). O padrão da imagem é fechado: a rede de gestão vem do tenant.
- **R5. Auditoria.** `auditd` com regras para identidade, sudo, SSH, configuração da Beta, módulos, montagens e Docker, imutáveis até o próximo boot (`-e 2`).
- **R6. CIS.** Perfil CIS Nível 1 Servidor do SCAP Security Guide para Debian 13, rodado com OpenSCAP. Nota e itens reprovados ficam registrados a cada versão. Para as bases RPM vale o perfil equivalente do SSG para RHEL 10 (não executado, tarefa T10).
- **R7. Verificador próprio.** `verificar-servidor` confere a imagem (estático, no build) e o sistema em execução (`--vivo`). O build falha se o verificador falhar.
- **R8. Digest fixado.** Toda imagem-base no Containerfile vem por digest. O conteúdo SSG vem por versão e SHA-512. A chave do repositório do Wazuh é conferida por impressão digital.
- **R9. Papéis e portes.** P: um nó com os papéis que o órgão contratou, exceto detecção, cujo SIEM fica no consórcio (`seguranca/deteccao-e-resposta` R3). M e G: papéis em máquinas separadas (identidade, aplicação, Workspace, DNS, detecção, gestão). A tabela de dimensionamento vem das medições das PoCs, com a origem de cada número.
- **R10. Instalação.** A imagem vai para o disco com `bootc install to-disk`, a partir do pendrive universal ou de uma ISO (portes P e M pequenos), e por PXE nos portes M e G. A implementação do pendrive é de outra frente.
- **R11. Custo zero.** Nenhum componente da imagem exige licença paga. A lista de componentes e licenças é conferida a cada release.
- **R12. Sem segredo.** A imagem não traz senha, chave SSH, token do Wazuh, nem segredo de tenant. Tudo isso entra pelo provisionamento (`estacao/instalador-e-provisionamento`, `gestao/configuracao-como-codigo`).

## 4. Critérios de aceite

- **CA1 (R1, R7).** A imagem de cada base constrói do zero e o verificador estático passa no último passo do build. Na base bootc, `bootc container lint` termina sem erro.
- **CA2 (R2, R3, R4).** Num contêiner da imagem com systemd, sobem o Docker com Swarm (um serviço em rede overlay chega a 1/1), o nftables com a tabela da Beta, o SSH e o fail2ban. Uma chave válida entra pela rede de gestão. Senha, root e chave desconhecida são recusados. Uma chave válida vinda de fora da rede de gestão não chega ao SSH.
- **CA3 (R4).** A tabela da Beta continua carregada depois que o Docker cria as dele, e o arquivo da Beta nunca usa `flush ruleset`.
- **CA4 (R5).** O kernel aceita todas as regras de auditoria da imagem.
- **CA5 (R6).** O OpenSCAP roda o perfil `cis_level1_server` do SSG para Debian 13 e o resultado (nota, contagem e regras reprovadas) fica em `alicerce/servidor/imagem/resultados/`. Cada regra reprovada tem causa conhecida: corrigida na imagem, artefato do ambiente de teste ou decisão do dono.
- **CA6 (R9).** Num contêiner da imagem, o módulo `alicerce/infra/modulos/aplicacao` (Dokploy) e o `dns-filtro` (Blocky) sobem, e a RAM do papel P parado é medida.
- **CA7 (R10).** O procedimento de instalação por pendrive, ISO e PXE está descrito com os comandos e o que precisa de hardware real.
- **CA8 (R8, R12).** Uma varredura estática não encontra chave privada, senha, caminho absoluto de máquina nem base sem digest.
- **CA9 (R2).** Em máquina real ou VM completa: `bootc upgrade` seguido de rollback termina com os serviços de volta, e um `unattended-upgrades` de teste aplica uma atualização de segurança do Debian sem reinício. `[humano]`.

## 5. Fora de escopo

- O pendrive universal e o manifesto `beta.pendrive/v2` (`laboratorio/pendrives-de-teste`). Esta spec só registra o que a imagem exige dele.
- Os módulos de cada papel (dono: `servidores/servidor-de-aplicacao`, `identidade/servidor-de-identidade`, `servidores/beta-workspace`, `servidores/dns-e-filtragem`, `seguranca/deteccao-e-resposta`, `gestao/agente-beta`).
- Escolha final da base da distro (`estacao/base-da-distro`).
- Hipervisor (neutro: `servidores/hipervisor-neutro`). Módulos de Proxmox ou libvirt ficam separados.
- Secure Boot, TPM e cifra de disco: dependem de hardware real e da decisão de custódia de chaves (`seguranca/*`).

## 6. Dependências

- Specs: `estacao/base-e-build` (padrão de Containerfile e verificador), `estacao/base-da-distro` (ADR), `estacao/instalador-e-provisionamento` (dono do contrato de perfil de uso), `gestao/configuracao-como-codigo` (dono do contrato do tenant, inclusive a rede de gestão), `servidores/servidor-de-aplicacao`, `servidores/dns-e-filtragem`, `servidores/beta-workspace`, `identidade/servidor-de-identidade`, `seguranca/deteccao-e-resposta`, `laboratorio/pendrives-de-teste`.
- ADRs: `servidores/hipervisor-neutro`, `servidores/edicoes-servidor-keycloak-dokploy`, `servidores/dokploy-nucleo-compilado-pela-beta`, `estacao/imutavel-preferido`, `estacao/base-da-distro`, `produto/custo-zero-de-licenca`.

## 7. Perguntas em aberto

1. **Base do servidor.** Fedora bootc, AlmaLinux 10 bootc ou Debian 13. Recomendação no plano (seção 2): AlmaLinux 10 bootc, pelo suporte longo, com Fedora bootc como base de desenvolvimento enquanto o laboratório não decide. Decisão do dono, depois de `estacao/base-da-distro`.
2. **Quem administra por SSH e como entra a chave.** A conta `beta-admin` não tem senha e usa `sudo` sem senha (a chave SSH é a autenticação). O CIS pede reautenticação no sudo. Manter assim, ou exigir uma segunda chave (certificado SSH de curta duração)? Recomendação: manter no MVP e abrir tarefa para certificados SSH.
3. **A rede de gestão por tenant.** O contrato (`gestao/configuracao-como-codigo`) precisa dos campos `rede_gestao_v4`, `rede_gestao_v6` e `rede_cluster_v4`. Fica como pedido à spec dona (T8).
