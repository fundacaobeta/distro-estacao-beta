# Plano — seguranca/deteccao-e-resposta

## 1. Arquitetura

```
Estação ──► agente Wazuh + auditd + nftables + (fail2ban ou CrowdSec local)
Servidor de identidade ──► logs Keycloak e Kerberos + agente
Servidor de aplicação ──► agente + Falco + logs do proxy + CrowdSec/fail2ban
Filtro de DNS ──► logs (4 regras de detecção; ver servidores/dns-e-filtragem)
Borda (M e G) ──► Suricata IDS (ET Open) [IPS inline só depois de 60 a 90 dias]
        │
        ▼
 [Manager Wazuh]  porte P: no consórcio, M: local ou consórcio, G: cluster próprio
        │
        ▼
 [Armazenamento e painel de logs de segurança]  (pilha a definir, pergunta em aberto 1)
        │
        ▼
 [SOC compartilhado]  nível 0 a 3, visão por tenant, MFA forte, lista fechada de ações
        │
        ├─ ações de contenção (lista fechada) ─► agente / diretório / Keycloak
        └─ runbook ─► órgão decide ─► ANPD (3 dias úteis), CTIR Gov, CERT.br, TCE, polícia
```

- O piso é o host. Bloqueio automático é local e reversível. Rede inline é a última camada.
- Em P, sem IDS de rede, o DNS controlado e o firewall no host compensam.
- **IDs do Wazuh:** a faixa 100500 a 100599 é reservada às regras locais da Beta (`estacao/politicas/eventos/wazuh/`).
- A escolha de uma pilha de logs única reduz peças a manter, mas só depois da comparação pedida pelo dono.
- Uma única fonte de inventário na frota (osquery com Fleet ou o syscollector do Wazuh), definida por `gestao/inventario-auditoria-lgpd`. Uma única fonte de CVE na frota: o detector do Wazuh.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Observação |
|---|---|---|---|
| Wazuh (agente, manager, indexador, painel) | SIEM, FIM, vulnerabilidades, resposta ativa | GPL-2.0 e Apache-2.0 | Indexador baseado em OpenSearch |
| auditd | Trilha do kernel | GPL-2.0 | Regras enxutas |
| nftables | Firewall | GPL-2.0 | Conjunto no pacote base |
| fail2ban | Bloqueio local | GPL (não verificado) | Piso do porte P |
| CrowdSec | Bloqueio e lista comunitária | A confirmar | Só se a análise de privacidade permitir (R6) |
| Suricata | IDS de rede | GPL-2.0 | Série 8.0; a 7.0 acabou em julho de 2026 |
| ET Open | Regras | BSD (SIDs 2000000 a 2799999) e GPL-2.0 em alguns antigos | Manter avisos; ET Pro e Snort Subscriber não entram |
| Falco | Detecção em contêiner | Apache-2.0 (não verificado) | Só no servidor de aplicação |
| Zeek | Registros de rede no porte G | BSD (não verificado) | Só G |
| AIDE | Integridade em servidor com estado | GPL (não verificado) | Imagem assinada cobre o desktop |
| OpenSearch | Armazenamento e análise | Apache-2.0 | Candidato |
| Elasticsearch e Kibana | Armazenamento e análise | Opção AGPL-3.0 desde 2024; outras licenças do Elastic não são OSI | Candidato; versão e licença conferidas na fonte |
| Grafana, Loki, Prometheus | Observabilidade | AGPL-3.0 (Grafana, Loki; não verificado) e Apache-2.0 (Prometheus) | Candidato; mais adequado a logs operacionais |
| MISP | Troca de indicadores | AGPL (não verificado) | Só com volume |

Excluídos: Graylog Open (SSPL, não OSI), Snort Subscriber e ET Pro (licença comercial), Zimbra e semelhantes (outro domínio).

## 3. Contratos

| Contrato | Dono | Situação |
|---|---|---|
| Identidade, eventos do Keycloak, claims | `identidade/servidor-de-identidade` | Apenas referenciado. Esta spec consome os logs |
| Tenant: destinos de alerta, nível de serviço, retenção, lista de IPs do órgão, resposta ativa | `gestao/configuracao-como-codigo` | Apenas referenciado. Propor lá a seção `seguranca:` com `nivel_soc`, `retencao_quente_dias`, `retencao_fria_meses`, `acoes_permitidas[]`, `ips_excluidos[]` |
| Pacote `estacao-beta-seguranca` | Este plano | Pacote da distro, versionado com a release |
| Lista fechada de ações de resposta | Este plano | `acoes-resposta.yaml`: nome, alvo, quem autoriza, como reverter, campo de registro |
| Formato do registro de ação | Este plano | `ator`, `tenant`, `alvo`, `acao`, `horario`, `autorizacao`, `resultado` |
| Contrato-modelo de operador (LGPD) | Este plano; revisão jurídica `[humano]` | Retenção, acesso, subcontratação, saída |
| Runbook de uma página | Este plano | `docs/` do domínio, com contatos e prazos |
| Eventos do filtro de DNS | `servidores/dns-e-filtragem` | Apenas referenciado |

## 4. Decisões

ADRs referenciadas: `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `produto/modelo-comercial-aberto-20-por-cento` (24x7 e projetos são cobrados à parte), `estacao/imutavel-preferido`, `estacao/nenhuma-instalacao-sem-ti`, `identidade/identidade-multiprovedor-keycloak`, `servidores/edicoes-servidor-keycloak-dokploy`, `servidores/cloudflare-somente-workers-e-access`. Uma ADR de arquitetura de detecção (camadas por porte, IDS versus IPS, critério de promoção) é exigida pelas issues e será escrita por outro fluxo depois da decisão do dono; esta spec não a cria.

Escolhas locais (premissas das sugestões de #29, #41 e #42, revogáveis):

- **L1.** Detecção em toda parte, bloqueio automático só no host e nos serviços expostos. IPS inline só em M e G, depois de 60 a 90 dias de IDS.
- **L2.** Sem IDS de rede em P. DNS controlado e firewall no host compensam.
- **L3.** Wazuh como SIEM em todos os portes. OpenSearch Security Analytics fica como reavaliação no porte G.
- **L4.** CrowdSec só consome, ou não se usa.
- **L5.** SOC: parceiro comercial opera no piloto, a Fundação é dona de regras, painel e contrato. Compartilhado em P, separado em M e G.
- **L6.** Resposta ativa por lista fechada de ações.
- **L7.** O SOC prepara a notificação, o órgão assina e envia.
- **L8.** Para equipe mínima, uma única pilha de armazenamento para logs de segurança e, se possível, para logs operacionais. A escolha final é do dono depois da comparação (CA12).
- **L9.** Retenção de 90 dias quente e 12 meses frio, ratificada pelo encarregado.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| O SOC compartilhado vira ponto único de comprometimento | Lista fechada de ações, MFA forte, sessão curta, auditoria trimestral de acessos, teste de intrusão do SOC (`[humano]`) |
| Bloqueio errado derruba o atendimento | Bloqueio só local e reversível, processo de liberação com prazo (R20), IPS inline só depois de 60 a 90 dias de IDS |
| Alerta sem ninguém para ler | Nível 1 do SOC em P, alertas ao consórcio, nunca ao órgão sem TI |
| Isolamento multi-tenant mal configurado | Teste de isolamento (CA5) antes de oferecer. Separação total em M e G |
| LGPD: o SOC lê logs com IP, usuário e horário | Contrato de operador, finalidade, retenção, acesso mínimo, parecer do encarregado |
| CrowdSec envia sinais que identificam o órgão | R6, análise do encarregado, fail2ban como fallback |
| Pilha de logs pesada demais no porte P | Manager no consórcio; medições em CA12 antes de fixar |
| Licença Elastic confusa (AGPL, SSPL, Elastic License) | Verificar a licença da versão exata na fonte; só a AGPL entra |
| Regras ET Open menos atualizadas que a versão paga | Complementar com indicadores do CTIR Gov e do CERT.br; não prometer cobertura |
| Dependência de equipe humana para 24x7 | Parceiro contratado como serviço (modelo comercial) |
| Fraude bancária é problema de processo, não de SO | Perfil de banco mais treinamento mais orientação de dupla aprovação, sem prometer o que a distro não controla |

## 6. Estratégia de teste

- **Laboratório de ataque:** força bruta no Keycloak e SSH, varredura de portas, binário novo em contêiner, DGA e DoH de teste. Tempo até o alerta medido (CA3).
- **Isolamento de tenant:** conta de analista A tentando ler B (CA5).
- **Lista fechada:** tentar executar ação fora da lista e verificar a recusa e o registro (CA6).
- **Retenção:** script de verificação (CA7).
- **Exercício de mesa de ransomware** com consórcio piloto, repetido em cadência a definir (CA8).
- **Perfil de banco:** isolamento de cookies e do token A3 (CA9).
- **Backup:** restauração testada (CA10).
- **Pilha de logs:** quadro comparativo e medição de RAM e disco no porte P (CA12).
- **DAST sem falso incidente:** origem fixa (CA13).
