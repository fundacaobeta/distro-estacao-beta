# Tarefas — gestao/inventario-auditoria-lgpd

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 0: medição e prova de conceito

- [ ] T1 Levantar no laboratório quais campos o osquery e o Wazuh coletam com a configuração mínima e quais deles são dado pessoal. Resultado: tabela de campos, com marca de dado pessoal.
- [ ] T2 Medir o volume diário de log por estação e por servidor (Wazuh, auditd, Keycloak, diretório) para dimensionar a retenção de 90 dias e 12 meses no porte P e M. Resultado: GB por dia e por tenant.
- [ ] T3 Capturar o tráfego de uma estação de teste por 24 horas. Resultado: lista de destinos, sem telemetria inesperada (base de CA7).
- [ ] T4 Verificar se o osquery e o painel UEM conseguem funcionar sem nome de usuário no inventário. Resultado: lista de campos a suprimir e como.

## Fase 1: política e listas

- [ ] T5 Redigir a política de dados e de telemetria (coleta mínima, o que não se coleta, nenhuma telemetria por padrão, agregados à Fundação). Resultado: documento em português claro.
- [ ] T6 Redigir a lista de tabelas aprovadas do osquery (`docs/dados/osquery-tabelas-aprovadas.md`) e o teste que compara consultas com a lista. Resultado: CA2 verde.
- [ ] T7 Redigir a tabela de eventos auditados com origem, base legal, retenção e quem acessa. Resultado: tabela publicada, marcada como "proposta, pendente de validação".
- [ ] T8 [humano] Validar com o encarregado e o jurídico: base legal, retenção, finalidade do inventário e do monitoramento. Resultado: parecer anexado à issue #9, ou lista de ajustes.
- [ ] T9 [humano] O dono decide a política de telemetria da distro (nenhuma, opt-in ou opt-out) e o escopo do painel agregado. Resultado: comentário "Decisão do dono" em #9 e ADR correspondente.
- [ ] T10 Redigir o aviso de transparência ao servidor público. Resultado: texto disponível na estação e no portal. [humano] revisão do encarregado (CA10).

## Fase 2: implementação por código

- [ ] T11 Bloco `dados` do `tenant.yaml` (retenção, coleta, compartilhamento de sinais) e valores limite no núcleo. Resultado: esquema validado em `gestao/configuracao-como-codigo`.
- [ ] T12 Configurar os coletores e o log central por tenant (módulos OpenTofu e Ansible), com separação por tenant. Resultado: CA14 verde. Depende de `seguranca/deteccao-e-resposta` para a escolha do log central.
- [ ] T13 Configurar auditd e as regras de eventos da lista, e o Wazuh opcional (regras locais em `local_rules.xml`). Resultado: CA4 verde com o script de provocação de eventos.
- [ ] T14 Papel `beta-auditor` no Keycloak e registro de quem consulta o log. Resultado: CA6 verde.
- [ ] T15 Log imutável fora do Git para eventos de mudança e acesso, em conjunto com `gestao/configuracao-como-codigo`. Resultado: consulta por hash de pacote funcionando.
- [ ] T16 Retenção por parâmetro: expirar e arquivar cifrado por tenant. Resultado: CA5 verde com prazos curtos.
- [ ] T17 Relatório de conformidade por secretaria a partir do painel UEM e do relato do agente. Resultado: CA9 verde.
- [ ] T18 Verificação automática de que nada captura URL, conteúdo, tela ou teclas. Resultado: CA3 verde.
- [ ] T19 Teste de captura de rede por release. Resultado: CA7 verde, com CrowdSec e compartilhamento de sinais desligados por padrão.

## Fase 3: incidente, contratos e direitos do titular

- [ ] T20 Runbook de resposta a incidente (isolar, revogar, reinstalar, comunicar à ANPD em 3 dias úteis). Resultado: documento e exercício de mesa com tempos medidos (CA11). [humano] participar do exercício e nomear quem decide por porte.
- [ ] T21 Modelo de contrato de operador e registro de operações por tenant. Resultado: modelo pronto (CA12). [humano] revisão jurídica e assinatura pelos órgãos.
- [ ] T22 Política por classe de dado para a Cloudflare e a transferência internacional (Resolução CD/ANPD 19/2024). Resultado: documento (CA13). [humano] revisão jurídica.
- [ ] T23 Procedimento de pedido de titular (acesso, correção, eliminação) e de descomissionamento de tenant. Resultado: CA15 verde em tenant de teste.
- [ ] T24 [humano] Nomear o encarregado de dados (DPO) por órgão piloto e definir quem lê o log imutável (controladoria, TCE, TCU). Resultado: nomes registrados fora do manuscrito, na issue.
- [ ] T25 Alinhar a política com a lista de eventos de `seguranca/deteccao-e-resposta` e com o log central escolhido. Resultado: nenhuma divergência entre as duas specs.
- [ ] T26 Gravar prazo de saída e justificativa das máquinas Windows no inventário e marcar prazo vencido no relatório. Resultado: CA16 verde.
