# Plano — servidores/servicos-de-base

## 1. Arquitetura
- **Porte P** (até 100 PCs, sem TI): um nó só, de preferência o appliance da Beta, com os serviços em contêiner ou VM leve. Backup em disco externo e numa cópia remota cifrada.
- **Porte M** (até 2 mil PCs): dois nós. Arquivos e impressão num nó, implantação e espelho no outro, com réplica do diretório. Backup local, remoto e imutável.
- **Porte G** (Betim, estado): serviços separados por função, espelho em cada unidade grande e cache nas escolas. Backup com cópia imutável.

Em todos os portes, os serviços leem a configuração do pacote assinado do tenant (`gestao/configuracao-como-codigo`) e expõem métricas para a pilha de monitoramento escolhida em `servidores/servidor-de-aplicacao`.

## 2. Componentes escolhidos e licenças
| Serviço | Componente candidato | Licença | Motivo |
|---|---|---|---|
| Arquivos | Samba (SMB) com ACL do diretório; snapshots btrfs ou ZFS expostos como "versões anteriores" | GPL-3.0 | Nativo para Windows e Linux; já faz parte do UCS ou do Samba AD |
| Impressão | CUPS como servidor central; IPP Everywhere | Apache-2.0 | Drivers só no servidor, o que preserva a imagem imutável |
| DHCP | Kea | MPL-2.0 | Configuração em JSON, fácil de versionar; suporta opções de boot |
| Implantação | iPXE + HTTP boot servido do espelho | GPL-2.0 (iPXE) | Simples, sem console pesado. FOG, Foreman e MAAS ficam como referência |
| Espelho OCI | Zot | Apache-2.0 | Registro OCI leve, com sincronização e assinatura |
| Espelho de pacotes | aptly (Debian) ou reposync com servidor HTTP (Fedora/Alma), conforme a base | MIT / GPL | Segue a escolha de `estacao/base-da-distro` |
| Backup | restic (arquivos), pgBackRest (PostgreSQL), snapshot do sistema de arquivos; Proxmox Backup Server quando houver Proxmox | BSD-2 / MIT / AGPL-3.0 | Livres, com cifra e deduplicação |

Todos os componentes são livres e gratuitos. As licenças marcadas devem ser conferidas na tarefa T2.

## 3. Contratos
- **Configuração:** bloco `servicos_base` do `tenant.yaml`. O formato é definido em `gestao/configuracao-como-codigo`, e esta spec só declara os campos que consome:
  - `arquivos`: pastas, grupos e cotas;
  - `impressao`: filas, modelos e local;
  - `dhcp`: modo, faixas e opções;
  - `implantacao`: URL do manifesto;
  - `espelho`: fontes e agenda;
  - `backup`: destinos, retenção, RPO e RTO.
- **Grupos e identidade:** os grupos `sec-*` do contrato de `identidade/servidor-de-identidade` dão acesso às pastas e às filas.
- **Manifesto de instalação:** formato definido em `estacao/instalador-e-provisionamento`. O servidor de implantação apenas o serve.
- **Métricas:** cada serviço expõe métricas no formato Prometheus ou por exporter.

## 4. Decisões
- **ADRs:**
  - [servidores/edicoes-servidor-keycloak-dokploy](../../../adr/servidores/edicoes-servidor-keycloak-dokploy.md)
  - [gestao/tudo-como-codigo](../../../adr/gestao/tudo-como-codigo.md)
  - [estacao/imutavel-preferido](../../../adr/estacao/imutavel-preferido.md)
- **Escolhas locais:**
  - Os drivers de impressora ficam no servidor, para não sujar a imagem imutável.
  - O DHCP convive com o do órgão por padrão, até que a resposta à pergunta 2 diga o contrário.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Ransomware criptografa o servidor e o backup local | Cópia imutável e cópia remota com chave fora do servidor; teste de restauração periódico |
| Impressora legada sem IPP Everywhere | Driver no servidor CUPS; lista de modelos homologados em `hardware/hardware-e-obsolescencia` |
| DHCP conflita com o roteador do órgão | Modo proxy como padrão; checagem de outro DHCP na rede antes de ativar |
| Link ruim impede atualização | Espelho local com sincronização noturna ou por mídia |
| Equipe mínima não consegue operar muitos serviços | Serviços sem estado onde possível, alertas automáticos e recriação a partir do código |

## 6. Estratégia de teste
- **Ambiente:** laboratório em VM com um tenant de teste completo, recriado do zero a cada release.
- **Restauração:** teste de restauração mensal automatizado em CI, destruindo o tenant e recriando com backup.
- **Impressão:** testes com 3 modelos reais do parque de Betim `[humano]`.
- **Desconexão:** atualização de 50 estações com a internet cortada.
