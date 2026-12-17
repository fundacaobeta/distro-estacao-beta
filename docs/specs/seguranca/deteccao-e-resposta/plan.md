# Plano — seguranca/deteccao-e-resposta

## 1. Arquitetura

```
Estação ──► agente Wazuh + auditd + nftables + fail2ban
Servidor de identidade ──► logs Keycloak e Kerberos + agente
Servidor de aplicação ──► agente + Falco + logs do proxy + fail2ban ou CrowdSec só local
Filtro de DNS ──► logs (4 regras de detecção; ver servidores/dns-e-filtragem)
Borda (M e G) ──► Suricata IDS (ET Open) [IPS inline só depois de 60 a 90 dias]
        │
        ▼
 [Manager Wazuh 5.x + Wazuh Indexer]  porte P: no consórcio, M: local ou consórcio, G: cluster próprio
        │   (na 5.x a detecção roda no indexador; o manager não funciona sem ele)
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
- **IDs do Wazuh (4.x):** a faixa 100500 a 100599 é reservada às regras locais da Beta (`estacao/politicas/eventos/wazuh/`); dentro dela, 100580 a 100585 são do antivírus (`beta-av-evento`). A faixa 100600 a 100699 é do laboratório de detecção (`lab/deteccao/wazuh/`).
- **Conteúdo 5.x:** na 5.x não há ID numérico. O conteúdo da Beta fica em `estacao/politicas/eventos/wazuh5/`: decoders YAML, regras Sigma (JSON, que é o que a API do Content Manager aceita para regra), integrações `beta-eventos`, `beta-av` e `beta-keycloak`, e um detector por integração. Todo título de regra começa com `Beta: `, porque o monitor de resposta ativa casa o título do achado.
- **Resposta ativa:** 4.x: `<active-response>` por `rules_id` no manager, e `lab/deteccao/acoes/fechar-ar.sh` tira do `shared/ar.conf` o que não está na lista. 5.x: configuração de resposta ativa no indexador (`block-ip`, `stateful`) mais um monitor de agregação (`bucket_level_monitor` do Alerting) por gatilho de `acoes-resposta.yaml`: conta os achados do título por `source.ip` e dispara com 8 ou mais (força bruta de SSH e de Keycloak, equivalentes de 5763 e 100602). A falha única nunca dispara resposta. A mensagem ao canal de resposta é `docId|índice` de um achado da agregação (`sample_documents`). `lab/deteccao/wazuh5/resposta5.py` apaga qualquer configuração ou monitor de resposta fora da lista e registra cada remoção em `beta-resposta-auditoria`. Na 5.x as respostas de reinício do agente saíram do módulo de resposta ativa.
- **Bloqueio que sobrevive ao reinício do agente:** o reinício do agente desfaz `firewall-drop` (4.x) e `block-ip` (5.x). Mitigação: script de resposta próprio que põe o IP num conjunto nftables com `timeout` (`lab/deteccao/acoes/beta-nft-drop.sh`, formatos 4.x e 5.x, `stateless` na 5.x), em que a expiração fica no kernel. Provado na 5.0 pelo caminho real (achado agregado, monitor, manager, agente): o bloqueio ficou depois de `wazuh-control restart` e saiu sozinho no prazo. Entra na lista no lugar de `block-ip` se o dono aprovar.
- **Telemetria e nuvem (5.x):** `plugins.content_manager.telemetry.enabled: false`, `catalog.update_on_start` e `update_on_schedule` em `false` no `opensearch.yml`. `update_on_demand` fica `true` só para carregar o conteúdo empacotado com o indexador sem rede (`POST /_plugins/_content_manager/update?offline=true`); sem isso um indexador novo não tem regras nem detectores. O detector de vulnerabilidades lê o feed de CVE do próprio indexador (consumidor `cti:catalog:consumer:vulnerabilities`); o pacote do indexador traz um snapshot de 165 MB que descompacta em 4,3 GB, e a fila do manager ocupou 8,7 GB. Não há opção de feed reduzido nem de URL de espelho na 5.0; fica desligado.
- **Latência 5.x:** detector do Security Analytics e monitor aceitam intervalo em segundos. Com detector de 10 s, monitor de 10 s e polling de resposta ativa do manager de 5 s, o bloqueio saiu 39 a 65 s depois da primeira falha; com detector e monitor de 20 s e polling de 30 s (padrão), 57 a 81 s; com detector de 1 min, 102 s (um caso). O polling só muda num arquivo do pacote (`cluster.json`).
- A escolha de uma pilha de logs única reduz peças a manter, mas só depois da comparação pedida pelo dono.
- Uma única fonte de inventário na frota (osquery com Fleet ou o syscollector do Wazuh), definida por `gestao/inventario-auditoria-lgpd`. Uma única fonte de CVE na frota: o detector do Wazuh.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Observação |
|---|---|---|---|
| Wazuh 5.x (agente, manager, indexador, painel) | SIEM, FIM, vulnerabilidades, resposta ativa | Motor AGPL-3.0 ou posterior; bibliotecas GPL-2.0 ou AGPL-3.0 (`seguranca/wazuh-5-agpl`); 4.14 era GPL-2.0 | Indexador baseado em OpenSearch 3.6 e obrigatório na 5.x; licença do repositório do indexador não verificada |
| auditd | Trilha do kernel | GPL-2.0 | Regras enxutas |
| nftables | Firewall | GPL-2.0 | Conjunto no pacote base |
| fail2ban | Bloqueio local | GPL-2.0 | Padrão nas estações (19 MiB de RAM) |
| CrowdSec | Bloqueio local nos servidores | MIT (motor, bouncer e hub) | Opcional, só local; rede de gestão do tenant no lugar da lista de IPs privados; 190 MiB de RAM |
| Suricata | IDS de rede | GPL-2.0 | Série 8.0; a 7.0 acabou em julho de 2026 |
| ET Open | Regras | BSD (SIDs 2000000 a 2799999) e GPL-2.0 em alguns antigos | Manter avisos; ET Pro e Snort Subscriber não entram |
| Falco | Detecção em contêiner | Apache-2.0 (drivers do kernel: não verificado) | Só no servidor de aplicação |
| Zeek | Registros de rede no porte G | BSD de 3 cláusulas | Só G |
| AIDE | Integridade em servidor com estado | GPL-2.0 ("ou posterior" não verificado) | Imagem assinada cobre o desktop |
| OpenSearch | Armazenamento e análise | Apache-2.0 | Candidato |
| Elasticsearch e Kibana | Armazenamento e análise | Opção AGPL-3.0 desde 2024; outras licenças do Elastic não são OSI | Candidato; versão e licença conferidas na fonte |
| Grafana, Loki, Prometheus | Observabilidade | AGPL-3.0-only (Grafana, Loki; bibliotecas de plugin Apache-2.0) e Apache-2.0 (Prometheus) | Candidato; mais adequado a logs operacionais |
| MISP | Troca de indicadores | AGPL-3.0 | Só com volume |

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
- **L4.** fail2ban nas estações; CrowdSec só local e opcional nos servidores, com a rede de gestão do tenant no lugar da lista de IPs privados (decisão do coordenador por delegação do dono, 17/12/2026).
- **L5.** SOC: parceiro comercial opera no piloto, a Fundação é dona de regras, painel e contrato. Compartilhado em P, separado em M e G.
- **L6.** Resposta ativa por lista fechada de ações, fechada também para as respostas internas do Wazuh (decisão do coordenador por delegação do dono, 17/12/2026).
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
| CrowdSec envia sinais que identificam o órgão | Só local, sem Central API (R6); fail2ban nas estações |
| CrowdSec ignora ataque vindo de IP privado | Trocar a lista `crowdsecurity/whitelists` pela rede de gestão do tenant |
| Reiniciar o agente Wazuh desfaz os bloqueios em curso | Conjunto nftables com `timeout` no kernel (`beta-nft-drop.sh`) ou bloqueio do fail2ban, que não depende do agente |
| Resposta 5.x dispara em cada achado, sem agregação | Monitor de agregação (bucket-level) no lugar da regra Sigma com `count() by`, que falha na 5.0; `resposta5.py` apaga monitor de resposta por documento (T33) |
| Valor do achado vem de log que usuário local escreve (`logger`) | Monitores estreitos, `allowlist` no agente para a rede de gestão, resposta sempre `stateful` |
| Wazuh 5.x pesado para o porte P | Medido: 3,5 GiB no contêiner com indexador (heap 1,5 GiB) e 1 agente; 2,1 GiB com heap de 768 MiB, detectores pré-empacotados desligados e sem a API do manager; o indexador foi morto 7 vezes pelo OOM da VM quando sobrava menos de 2 GiB. Manager no consórcio |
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
