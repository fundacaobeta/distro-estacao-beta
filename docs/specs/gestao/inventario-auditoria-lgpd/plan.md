# Plano — gestao/inventario-auditoria-lgpd

## 1. Arquitetura

```
 Estação ──osquery (tabelas aprovadas)──► painel UEM do tenant (inventário, conformidade)
    │                                          │ API agregada, sem dado pessoal
    ├─ agente de pull ── relato (máquina+secretaria) ─┤──► relatório da Fundação (contagens)
    ├─ Wazuh (opcional, 4 GB ou mais) ──► servidor de detecção do tenant (eventos, FIM, SCA)
    │
 Servidores: diretório/UCS, Keycloak, apps (Dokploy), proxy ──► log do tenant (separado por tenant)
                                                          │
 Pipeline do tenant: PR, promoção, trava, exceção, chave ─┴──► log imutável (retenção sem alteração)

 Acesso: papel `beta-auditor` (Keycloak) lê; toda consulta é registrada.
```

- **Uma fonte de inventário.** O osquery alimenta o painel UEM. O Wazuh não duplica inventário. O GLPI, se existir, recebe por API.
- **Coleta mínima.** A lista de tabelas aprovada limita o osquery. O Wazuh só coleta o que a lista de eventos pede.
- **Dado por tenant.** Cada tenant tem seu painel e seu log. A Fundação vê só contagens agregadas.
- **Decisões jurídicas por pessoas.** O agente de IA redige os textos e prepara os testes. A base legal, a retenção final e o contrato de operador são validados por pessoas.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Manutenção |
|---|---|---|---|
| osquery | Inventário e consulta de estado | Apache-2.0 / GPL-2.0 | Baixa |
| Painel UEM (Fleet Free ou OpenUEM) | Inventário, relatório por secretaria | MIT (sem `ee/`) / Apache-2.0 | Média (`gestao/beta-control-uem`) |
| Wazuh (agente e servidor, opcional) | Eventos de segurança, FIM, avaliação CIS | GPL-2.0 / Apache-2.0 | Média. Servidor recomendado para até 100 agentes: 4 vCPU e 8 GB (quickstart) |
| auditd | Elevação de privilégio, alteração em `/etc` | GPL-2.0 | Baixa |
| Keycloak e diretório | Eventos de login e administração | Apache-2.0 / conforme `identidade/servidor-de-identidade` | Já existente |
| Log central por tenant | Armazenamento e consulta de logs | A definir em `seguranca/deteccao-e-resposta` (candidatos: indexador do Wazuh, Loki) | Média. Escolher o que o Wazuh já traz, para reduzir peças |
| Armazenamento imutável (retenção sem alteração) | Cópia dos eventos de mudança | A definir (objeto com retenção, ou log de transparência privado) | Média |
| OpenTofu e Ansible | Configuração da retenção e dos coletores | MPL-2.0 / GPL-3.0 | Já existentes |
| Aviso de transparência (documento) | Transparência ao servidor | CC BY-SA (proposta) | Baixa |

Custo zero: nenhuma assinatura (ADR `produto/custo-zero-de-licenca`). CrowdSec sem Central API por padrão.

## 3. Contratos

**Esta spec é dona de:** a política de dados, a lista de eventos auditados, a lista de tabelas do osquery e a política de retenção. As outras specs só as referenciam.

### 3.1 Lista de tabelas do osquery

Arquivo versionado `docs/dados/osquery-tabelas-aprovadas.md`. Formato por tabela: nome, finalidade, campos coletados, intervalo, se contém dado pessoal, edição. Proposta inicial (a aprovar): `system_info`, `os_version`, `uptime`, `cpu_info`, `memory_info`, `disk_info` (campos de capacidade), `mounts`, `interface_addresses` (sem MAC de dispositivos pessoais), `deb_packages` ou `rpm_packages` ou `flatpak`, `listening_ports`, `usb_devices` (classe e identificador, sem conteúdo), `file` (somente arquivos de política em caminhos fixos), `systemd_units`. Não entram: tabelas de histórico de navegação, `shell_history`, `process_open_files` genérico, conteúdo de arquivos.

### 3.2 Eventos auditados

| Evento | Origem | Base legal (a validar) | Retenção padrão (proposta) | Quem acessa |
|---|---|---|---|---|
| Login e falha de login | Diretório, Keycloak, SSH | Segurança (LGPD art. 46) | 90 dias pesquisável, 12 meses arquivo cifrado | `beta-auditor`, `beta-ti` do tenant |
| Elevação de privilégio, conta privilegiada criada ou alterada | auditd, diretório | Segurança | Idem | `beta-auditor` |
| Negação do bloqueio de execução ou de dispositivo | Estação (fapolicyd/USB), Wazuh | Segurança | Idem | `beta-ti`, `beta-auditor` |
| Alteração de arquivos de política e de `/etc` | osquery, Wazuh FIM | Segurança | Idem | `beta-ti`, `beta-auditor` |
| Instalação ou remoção de pacote | Agente de pull, gerenciador | Segurança e gestão de ativos | Idem | `beta-ti` |
| Alerta de IDS, bloqueio de CrowdSec ou fail2ban | Rede, servidor | Segurança | Idem | `beta-ti`, `beta-auditor` |
| Execução suspeita em contêiner | Falco ou equivalente | Segurança | Idem | `beta-ti` |
| Falha de verificação de assinatura | Agente de pull, instalador | Segurança | 12 meses | `beta-ti`, Fundação (só contagem) |
| Promoção de canal, trava, exceção, chave, acesso ao cofre | Pipeline do tenant | Prestação de contas | 12 meses ou mais, no log imutável | `beta-auditor`, controladoria |
| Consulta ao log por auditor | Log central | Controle de acesso | Idem logs | `beta-auditor-chefe` (a definir) |

As colunas "base legal" e "retenção" são propostas. A validação é da pessoa encarregada e do jurídico.

### 3.3 Dados que não se coletam

URL navegada, conteúdo de arquivos e de e-mails, tela e teclas. Nenhuma política de tenant pode ligar isso. Mudança exige alterar o núcleo e a revisão desta spec (é uma trava do núcleo em `gestao/configuracao-como-codigo`).

### 3.4 Identificação

O relato do agente e o inventário usam `maquina` (identificador interno) e `secretaria`. Nome de usuário só aparece nos logs de autenticação, que têm acesso restrito.

### 3.5 Telemetria

Sem envio à Fundação por padrão. A Fundação recebe SBOM e versões que ela mesma publica. CrowdSec Central API desligada. Qualquer compartilhamento é opt-in do controlador, por um ponto único do consórcio, com registro da decisão. Os contadores agregados do painel são os únicos dados que a Fundação lê, com `tenant`, totais por plataforma, versão do pacote e conformidade.

### 3.6 Resposta a incidente

Fluxo: alerta no SIEM → classificação (há dado pessoal com risco relevante?) → decisão do controlador → ações pré-aprovadas (isolar estação por regra de rede, revogar credencial e encerrar sessões no Keycloak, reinstalar imagem) → comunicação à ANPD em até 3 dias úteis do conhecimento, quando exigido → relatório. O runbook diz quem decide em cada porte (porte P: o responsável do órgão com o parceiro do consórcio).

### 3.7 Retenção por código

`tenant.yaml` aceita `dados.retencao` (`pesquisavel_dias`, `arquivo_meses`) dentro de limites do núcleo. O valor é aplicado pelos módulos do log central. O padrão é o do §3.2.

## 4. Decisões

ADRs referenciadas:

- `produto/custo-zero-de-licenca` e `produto/desenvolver-o-minimo`: sem ferramenta paga e sem código novo de coleta.
- `produto/equipe-ia-e-comunidade`: o que é jurídico fica para pessoas.
- `gestao/beta-control-uem-multiplataforma`: osquery como agente de observação.
- `gestao/tudo-como-codigo`: retenção e coleta como código.
- `servidores/cloudflare-somente-workers-e-access`: limita o que passa pela Cloudflare.

Escolhas locais:

- **L1.** Uma fonte de inventário (osquery) e uma fonte de eventos de segurança (Wazuh quando instalado, auditd e logs do servidor nos demais casos). Evita relatórios divergentes.
- **L2.** Privacidade por padrão: máquina e secretaria, não a pessoa.
- **L3.** Telemetria zero por padrão, e agregados só para a Fundação.
- **L4.** Retenção de 90 dias e 12 meses, como proposta a validar. O prazo vira parâmetro por tenant.
- **L5.** Logs separados por tenant e a Fundação sem acesso a log de usuário.
- **L6.** O log imutável guarda só eventos de mudança e de acesso, e não todos os logs, para reduzir custo e manutenção.
- **L7.** O Wazuh é opcional por edição. Sem ele, o FIM do osquery e a detecção na rede (spec de detecção) cobrem o mínimo.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| O osquery consulta quase tudo e vira vigilância | Lista de tabelas aprovada, teste no CI, publicação ao servidor, mudança só por PR com revisão |
| Retenção inadequada | Parâmetro por tenant, validação jurídica antes de fixar, teste de expiração |
| Log vaza dado pessoal entre tenants | Separação por tenant, teste de isolamento, papel de auditor com registro de consulta |
| Incidente sem responsável definido | Runbook com decisor por porte, exercício de mesa |
| Cloudflare como transferência internacional | Política por classe de dado, uso limitado a Workers e Access, revisão jurídica |
| Dependência de revisão humana atrasa o cronograma | Redigir cedo, submeter ao encarregado no início, registrar pendências como issue |
| Log central pesado para o porte P | Para o porte P, retenção menor e Wazuh só se pedido. Dimensionamento do Wazuh medido no laboratório |
| Operador estrangeiro | Cláusula no contrato de operador e registro de transferência |
| Telemetria vaza em atualização de componente | Captura de rede por release (CA7) |

## 6. Estratégia de teste

1. **Estáticos:** teste que compara as consultas do osquery com a lista aprovada, varredura de configuração contra URL, tela e teclas, validação do bloco `dados` do `tenant.yaml`.
2. **Laboratório de eventos:** script que provoca cada evento da lista R4 (login falho, `sudo`, alteração de `/etc`, instalação de pacote, USB bloqueado, assinatura inválida) e confere que o evento chega ao log.
3. **Captura de rede:** 24 horas de uso normal de uma estação de teste, sem telemetria inesperada.
4. **Isolamento:** dois tenants de teste, operador de um sem ler o outro. Registro de consulta do auditor.
5. **Retenção:** prazos curtos de teste, conferir expiração e arquivamento cifrado.
6. **Exercício de mesa:** incidente simulado com o runbook, tempo por passo.
7. **Revisão humana:** textos de política, aviso de transparência e contrato de operador revisados pelo encarregado e pelo jurídico.
