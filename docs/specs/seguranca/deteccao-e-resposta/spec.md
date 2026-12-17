# Spec seguranca/deteccao-e-resposta — Detecção, SOC compartilhado e resposta a incidentes

## 1. Contexto

Prefeituras sem equipe de segurança são alvo de ransomware e de fraude bancária (#29: Itu/SP, Chapadão do Sul/MS, Senador Pompeu/CE com R$ 2,7 milhões perdidos). A #41 define os sensores por porte (rede, host, contêiner, firewall, SIEM) e a #42 define quem lê os alertas: um SOC compartilhado por consórcio, com visão separada por prefeitura, papéis na LGPD e integração com CTIR Gov, CERT.br e ANPD. A #29 pede o modelo de ameaça, o pacote mínimo de segurança, o runbook de incidente e a política de backup. Não há comentário "Decisão do dono" nessas issues; as sugestões entram como premissa. A decisão do dono sobre observabilidade (comparar Grafana, Prometheus e Loki com Elastic e OpenSearch) vale também para a camada de logs de segurança.

## 2. Objetivo

Cada porte (P, M, G) tem um piso de detecção que funciona sem alguém lendo tela, um serviço de triagem com nível definido, ações de contenção limitadas a uma lista fechada, e um runbook de incidente de uma página com os prazos legais. O bloqueio automático acontece só onde é local e reversível.

## 3. Requisitos

- **R1.** Modelo de ameaça resumido (ransomware, fraude bancária, vazamento, insider), com o que a distro cobre e o que fica no servidor, na rede e no processo.
- **R2.** Pacote base `estacao-beta-seguranca` com regras nftables (negar entrada por padrão, limitar taxa de SSH e login), auditd com regras mínimas, fail2ban e agente Wazuh configurado. Nas estações a contenção de força bruta é o fail2ban (19 MiB de RAM medidos), porque a Lite tem 2 GB. Nos servidores, o CrowdSec é opcional, só local (sem Central API), com a lista de IPs privados permitidos (`crowdsecurity/whitelists`) trocada pela rede de gestão do tenant, para que um ataque vindo de 10.x, 172.16.x ou 192.168.x seja banido. Decisão do coordenador por delegação do dono, 17/12/2026.
- **R3.** Piso por porte: P (agente em estações e servidores, firewall, fail2ban ou CrowdSec, sem IDS de rede, SIEM no consórcio), M (mais manager local ou do consórcio, Falco no servidor de aplicação, Suricata em modo IDS se houver quem leia), G (SIEM próprio, Zeek e IPS seletivo).
- **R4.** Bloqueio automático só no host e nos serviços expostos (nftables, fail2ban nas estações, CrowdSec opcional nos servidores). O bloqueio tem de sobreviver ao reinício do agente Wazuh: o reinício desfaz as respostas ativas em curso, nas séries 4.x e 5.x. IPS inline de rede só em M e G, depois de 60 a 90 dias de IDS e com lista de exceções e rollback.
- **R5.** Regras de rede: Suricata com ET Open espelhado e assinado pela Beta, com os avisos de licença mantidos. ET Pro e regras Snort Subscriber não entram.
- **R6.** CrowdSec, quando usado nos servidores, roda só local: sem inscrição na Central API, sem lista comunitária e sem envio de sinais. Uma ligação futura à Central API (só pelo consórcio, sem contexto de alerta) depende da análise do encarregado (T4, T24).
- **R7.** SIEM padrão: Wazuh 5.x, com o motor em AGPL-3.0 (`seguranca/wazuh-5-agpl`): toda modificação própria é publicada como contribuição upstream ou em fork público, sem patch fechado. Na 5.x o Wazuh Indexer é obrigatório (a detecção roda nele), o conteúdo próprio é decoder YAML e regra Sigma, e o ping de telemetria e a busca de conteúdo na Wazuh CTI ficam desligados por padrão nos tenants da Beta. As regras 4.x continuam mantidas até a 5.x estar em produção. A pilha de armazenamento e consulta de logs de segurança fica a definir; Wazuh, com a pilha de armazenamento e consulta de logs de segurança a definir na comparação de observabilidade (pergunta em aberto 1). Logs de segurança ficam separados dos operacionais, com retenção e acesso diferentes.
- **R8.** Eventos críticos do servidor de identidade desde o dia 1: força bruta no Keycloak, falha de pré-autenticação Kerberos, criação de conta privilegiada e mudança de política.
- **R9.** O desktop não coleta URL navegada nem conteúdo por padrão.
- **R10.** Níveis de serviço do SOC: 0 autosserviço, 1 horário comercial pelo consórcio ou Fundação, 2 nível 1 mais plantão 24x7 por parceiro, 3 SOC próprio 24x7. P usa o nível 1 sem SIEM local, M nível 1 com parceiro opcional, G nível 3 com parceiro nos picos.
- **R11.** Isolamento por tenant: analista do tenant A não vê dados do B. Premissa: compartilhado em P, separado em M e G.
- **R12.** Resposta ativa nos desktops limitada a uma lista fechada de ações (`acoes-resposta.yaml`: hoje bloquear IP; depois isolar a rede, desabilitar conta e restaurar da quarentena, esta definida em `seguranca/defesa-contra-malware` R12), cada uma registrada, com autorização definida. A lista é fechada de verdade: nenhuma resposta interna do Wazuh fora dela fica disponível, inclusive `restart-wazuh0` e `restart-ossec0` do `shared/ar.conf` na 4.x e qualquer configuração de resposta ativa do indexador na 5.x. Sem comando remoto livre.
- **R13.** Acesso de analista por Keycloak do SOC, com MFA forte, sessão curta e trilha de quem consultou qual log de qual prefeitura.
- **R14.** Retenção: a da tabela de `gestao/inventario-auditoria-lgpd` R5, sem valores próprios. Sem logs de usuário enviados à Fundação por padrão. O analista só vê eventos de segurança, e logs de aplicação com dado de cidadão ficam no órgão.
- **R15.** Runbook de incidente de uma página (detecção, triagem, contenção, comunicação, recuperação, lições aprendidas). Prazo ANPD de 3 dias úteis a partir do conhecimento, com quem decide. A controladora (prefeitura) decide comunicar. O SOC prepara o texto e o órgão assina e envia. Contatos de CTIR Gov, CERT.br, TCE e polícia no runbook.
- **R16.** Fraude bancária: perfil de navegador dedicado ao internet banking (token A3 só nesse perfil), orientação de dupla aprovação e alertas, e material de treinamento anti-engenharia social.
- **R17.** Backup: política com cópia 3-2-1 e uma cópia imutável ou offline, e teste de restauração periódico. O mecanismo vem de `servidores/servidor-de-aplicacao` para o papel Aplicação e dos demais papéis. Esta spec fixa a exigência de teste.
- **R18.** Mapeamento do pacote e do SOC a CIS Controls e ao PPSI 2.0, com as lacunas explícitas. Nenhum número de controle é citado sem leitura do framework.
- **R19.** Os scanners autorizados do DAST (`seguranca/cadeia-de-software-segura`) usam origem fixa e aviso prévio, para não virarem incidente falso.
- **R20.** IP de servidor público ou cidadão bloqueado por engano tem processo de liberação com prazo.
- **R21.** Contrato-modelo de operador (LGPD) cobre retenção, acesso, subcontratação e saída do consórcio com exportação dos logs.
- **R22.** Custo zero de licença: nenhuma ferramenta paga. O plantão 24x7 e o SOC contratado são serviço, fora da licença, e entram no modelo comercial.

## 4. Critérios de aceite

- **CA1 (R2, R3).** O pacote instala em estação e servidor de laboratório e entrega as regras e o agente conforme o porte.
- **CA2 (R4).** Ataque simulado de força bruta no Keycloak e em SSH é bloqueado no host e o desbloqueio funciona. Nenhum bloqueio de rede inline em P.
- **CA3 (R3, R5, R7, R8).** Ataque simulado (força bruta no Keycloak, varredura de portas, binário novo em contêiner) gera alerta no SIEM, com tempo medido por ataque. Meta a ratificar.
- **CA4 (R6).** Diagrama de fluxo de dados do CrowdSec aprovado pelo encarregado, mostrando que só o consórcio chega à Central API. Ou registro de que não se usa CrowdSec.
- **CA5 (R10, R11).** Descrição dos níveis 0 a 3 com o que cada um entrega e o que não cobre. Teste de isolamento: usuário analista do tenant A não lê nada do tenant B.
- **CA6 (R12, R13).** A lista fechada de ações, incluindo "restaurar da quarentena", está publicada e executável. Uma ação fora da lista é recusada, inclusive `restart-wazuh0` e `restart-ossec0` (o teste T6 falha se uma delas for aceita). Cada ação grava registro com autor, alvo e horário.
- **CA7 (R14).** Retenção configurada e verificada por script em um tenant de laboratório.
- **CA8 (R15).** Runbook de uma página testado em exercício de mesa com um consórcio piloto, com relatório de lacunas.
- **CA9 (R16).** Perfil de banco instalado em estação de laboratório isola cookies e token do restante da navegação.
- **CA10 (R17).** Restauração testada (ver CA5 de `servidores/servidor-de-aplicacao`) e registrada no relatório do tenant.
- **CA11 (R18).** Quadro de mapeamento a CIS e PPSI com lacunas explícitas.
- **CA12 (R7).** Há quadro comparativo da camada de logs de segurança (OpenSearch, Elastic AGPL, Loki) com licença lida na fonte, RAM e disco medidos, e conclusão sobre reaproveitar a mesma pilha do servidor de aplicação.
- **CA13 (R19, R20).** Teste de DAST com origem fixa não abre incidente. Um IP bloqueado de teste é liberado dentro do prazo definido.
- **CA14 (R21).** Contrato-modelo revisado por advogado.
- **CA15 (R22).** Lista de componentes sem licença paga.

## 5. Fora de escopo

- SOC 24x7 próprio da Fundação no início.
- Antivírus ou EDR comercial.
- Resposta a incidente em sistemas de terceiros que a distro não controla (ERP da prefeitura). A recomendação é isolamento por rede ou VDI.
- Seguro cibernético.
- Divulgação de vulnerabilidade e CVE da distro (`produto/governanca-e-licencas`).
- Filtro de DNS (`servidores/dns-e-filtragem`), exceto como fonte de eventos.
- Verificação da cadeia de software (`seguranca/cadeia-de-software-segura`).
- Contrato de identidade (`identidade/servidor-de-identidade`) e tenant (`gestao/configuracao-como-codigo`).

## 6. Dependências

- Specs: `identidade/servidor-de-identidade` (dono do contrato de identidade; eventos do Keycloak), `gestao/configuracao-como-codigo` (dono do contrato do tenant; regras, destinos de alerta, retenção), `gestao/inventario-auditoria-lgpd`, `servidores/servidor-de-aplicacao`, `servidores/dns-e-filtragem`, `servidores/beta-workspace` (reputação e eventos de e-mail), `seguranca/cadeia-de-software-segura`, `estacao/travas-shadow-ti`, `estacao/navegador-gerenciado` (perfil de banco), `produto/operacao-gerenciada` (SLA e preço do SOC), `hardware/hardware-e-obsolescencia` (appliance), `laboratorio/laboratorio-e-benchmarks`.
- ADRs: `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `produto/modelo-comercial-aberto-20-por-cento`, `estacao/imutavel-preferido`, `estacao/nenhuma-instalacao-sem-ti`, `identidade/identidade-multiprovedor-keycloak`, `servidores/edicoes-servidor-keycloak-dokploy`, `servidores/cloudflare-somente-workers-e-access`.

## 7. Perguntas em aberto

Sem decisão do dono nas issues. As sugestões estão no plano como premissa.

1. **Pilha de logs e observabilidade de segurança.** Pela orientação do dono: Grafana, Prometheus e Loki contra Elastic (opção AGPL desde 2024) e OpenSearch (Apache-2.0). O Wazuh Indexer é baseado em OpenSearch, o que favorece OpenSearch no SIEM. A decisão é conjunta com a pergunta 1 de `servidores/servidor-de-aplicacao`, para não ter duas pilhas.
2. **Modelo de bloqueio e IDS no porte P (#41, P1 e P4).** Sugestão: detectar em toda parte, bloquear só no host, sem IDS de rede em P.
3. **CrowdSec (#41, P2).** Fechada pelo coordenador (delegação do dono, 17/12/2026): fail2ban nas estações; CrowdSec só local e opcional nos servidores, com a rede de gestão do tenant no lugar da lista de IPs privados. A Central API continua dependendo do encarregado.
4. **Quem opera o SOC no piloto (#42, P1).** Sugestão: parceiro comercial com a Fundação dona de regras, painel e contrato. Isso é custo de serviço, não de licença.
5. **Isolamento entre prefeituras (#42, P2).** Sugestão: separado em M e G, compartilhado em P, com a configuração multi-tenant validada antes de prometer.
6. **Resposta ativa (#42, P3).** Fechada pelo coordenador (delegação do dono, 17/12/2026): lista fechada de verdade, sem as respostas internas de reinício do Wazuh.
7. **Quem comunica ANPD, CTIR Gov e CERT.br (#42, P4).** Sugestão: o SOC prepara, o órgão assina e envia.
8. **A Fundação oferece resposta a incidentes (#29, P1) e qual o escopo (#29, P2).** Sugestão: horário comercial mais parceiro 24x7; estação mais backup e servidores do cliente; pacote completo só por parceiro.
9. **Fraude bancária no produto (#29, P3).** Sugestão: sim, perfil de banco e treinamento.
10. **Pontos sem sugestão fechada:** SLA de reconhecimento e de contenção por severidade; onde fica o SOC (território brasileiro); financiamento (taxa do consórcio, contrato por prefeitura ou pacote); frequência de exercícios; condições de adesão de município ao CTIR Gov e à ReGIC.
