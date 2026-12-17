# Tarefas — seguranca/deteccao-e-resposta

`[humano]` marca o que um agente de IA não faz sozinho.

## Fase 1 — Prova de conceito e medição

- [ ] T1 Subir Wazuh em laboratório com agente em uma estação, no servidor de identidade e no servidor de aplicação. Resultado: eventos chegando por porte.
- [ ] T2 Comparar a pilha de logs de segurança: OpenSearch (Wazuh Indexer), Elasticsearch e Kibana na opção AGPL-3.0, Loki com Grafana. Resultado: licença lida na fonte, RAM e disco no porte P, esforço de manter, e conclusão sobre reuso com `servidores/servidor-de-aplicacao` (CA12).
- [ ] T3 Montar o laboratório de ataque (força bruta no Keycloak e SSH, varredura, binário novo em contêiner). Resultado: tempo até o alerta por ataque (CA3).
- [ ] T4 Ler a política de privacidade do CrowdSec e testar se receber a lista exige enviar sinais. Resultado: dizer se usa CrowdSec ou fail2ban (R6, CA4). `[humano]` encarregado revisa.
- [ ] T5 Testar o isolamento por tenant no Wazuh com perfis e índices separados. Resultado: dizer se o modelo compartilhado vale em P (CA5).
- [x] T6 Testar a resposta ativa do Wazuh e limitá-la à lista fechada. Resultado: ação fora da lista é recusada (CA6). Feito em `lab/deteccao`: 4.14.11 com `fechar-ar.sh` (recusa `restart-wazuh0` e `restart-ossec0`) e 5.0 com `resposta5.py`. Falta o registro da tentativa recusada.
- [ ] T7 Medir Suricata com ET Open em hardware de borda de M e G. Resultado: consumo e taxa de falso positivo em 60 dias de IDS.
- [ ] T8 Confirmar licenças marcadas "não verificado" (fail2ban, Falco, Zeek, AIDE, MISP, Grafana, Loki). Resultado: lista sem pendência (CA15). Feito em `lab/deteccao/ESTUDO.md`, menos o Wazuh Indexer, os drivers do Falco e o "ou posterior" do AIDE.
- [ ] T9 Ler o PPSI 2.0 e os CIS Controls e mapear. Resultado: quadro com lacunas (CA11).

## Fase 2 — Núcleo

- [ ] T10 Construir o pacote `estacao-beta-seguranca` (nftables, auditd, fail2ban ou CrowdSec, agente Wazuh). Resultado: CA1.
- [ ] T11 Escrever as regras de detecção do servidor de identidade e dos eventos críticos. Resultado: CA3, parte de identidade.
- [ ] T12 Escrever `acoes-resposta.yaml`, a execução e o registro. Resultado: CA6.
- [ ] T13 Propor ao dono do contrato do tenant (`gestao/configuracao-como-codigo`) a seção `seguranca:` e consumir o que for aceito.
- [ ] T14 Configurar retenção quente, fria e o script de verificação. Resultado: CA7.
- [ ] T15 Configurar o espelho de ET Open assinado pela Beta, com avisos de licença. Resultado: o sensor baixa só do espelho.
- [ ] T16 Escrever o perfil de navegador de internet banking com `estacao/navegador-gerenciado`. Resultado: CA9.
- [ ] T17 Escrever o runbook de uma página e o modelo de notificação à ANPD, CTIR Gov, CERT.br e TCE. Resultado: CA8, texto.
- [ ] T18 Escrever o modelo de ameaça (ransomware, fraude, vazamento, insider) e o pacote mínimo do município. Resultado: R1 documentado.
- [ ] T19 Escrever a política de liberação de IP e a origem fixa dos scanners autorizados. Resultado: CA13.
- [ ] T20 Ligar o backup e a restauração testada de `servidores/servidor-de-aplicacao` ao relatório do tenant. Resultado: CA10.

## Fase 3 — Aprovações, jurídico e operação

- [ ] T21 `[humano]` Dono responde as perguntas em aberto 1 a 10.
- [ ] T22 `[humano]` Contratar ou escolher o parceiro 24x7 e a Fundação assinar o contrato. Definir SLA de reconhecimento e contenção.
- [ ] T23 `[humano]` Jurídico revisa o contrato-modelo de operador (LGPD) e a base legal do SOC (CA14).
- [ ] T24 `[humano]` Encarregado ratifica retenção, acesso e a análise de privacidade do CrowdSec.
- [ ] T25 `[humano]` Executar o exercício de mesa com um consórcio piloto e registrar lacunas (CA8).
- [ ] T26 `[humano]` Contatar CTIR Gov e CERT.br para saber condições de adesão de município e consórcio.
- [ ] T27 `[humano]` Auditoria trimestral de acessos do SOC e teste de intrusão do próprio SOC.
- [ ] T28 `[humano]` Acesso físico: espelhamento de porta ou TAP na borda do órgão de M e G, quando houver Suricata.

## Fase 4 — Entrega

- [ ] T29 Publicar o quadro de CIS e PPSI e a descrição dos níveis 0 a 3 (CA5, CA11).
- [ ] T30 Atualizar a spec com as perguntas fechadas e referenciar a ADR de detecção quando ela existir.
- [ ] T32 Levar o conteúdo 5.x (`estacao/politicas/eventos/wazuh5/`) ao pacote e ao repositório do tenant, com `publicar.py` no lugar da cópia de XML para o manager.
- [ ] T33 Força bruta por agregação na 5.x (equivalente às regras 5763 e 100602). A regra Sigma com `count() by source.ip` falhou no Security Analytics da 5.0 (`experimentos/ssh-forca-bruta-agregacao.json`). Resultado: monitor de resposta ativa só sobre a regra agregada.
- [ ] T34 Bloqueio persistente: trocar `firewall-drop` e `block-ip` por `beta-nft-drop.sh` (conjunto nftables com `timeout`) na lista fechada, depois de aprovação. Resultado: reiniciar o agente não desfaz o bloqueio.
- [ ] T35 Registrar a tentativa de ação fora da lista (o manager 4.x não registra; na 5.x, quem cria configuração de resposta é quem tem acesso à API do indexador). Resultado: CA6, parte do registro.
- [ ] T31 Incluir a ação "restaurar da quarentena" na lista fechada, com registro de autor, alvo e horário, junto com T12 de `seguranca/defesa-contra-malware`. Resultado: CA6.
