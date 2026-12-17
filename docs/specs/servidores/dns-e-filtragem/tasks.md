# Tarefas — servidores/dns-e-filtragem

`[humano]` marca o que um agente de IA não faz sozinho.

## Fase 1 — Prova de conceito e medição

- [ ] T1 Montar laboratório com Samba AD e outro com FreeIPA, cada um com Unbound e um filtro. Resultado: CA1 medido para AdGuard Home, Blocky, Pi-hole v6 e Technitium.
- [ ] T2 Medir cada filtro com 1.000 clientes simulados: latência de resolução e memória. Resultado: tabela comparativa (CA11).
- [ ] T3 Testar a deriva: AdGuard Home com configuração gerada, edição pela interface e reconciliação. Resultado: dizer se o AdGuard Home serve como alternativa documentada (o padrão é o Blocky, `servidores/dns-filtro-blocky`).
- [ ] T4 Testar contorno: DoH, DoT, porta 53 externa, canário e Chromium com política. Resultado: CA2.
- [ ] T5 Testar falha e link ruim: reiniciar filtro, derrubar nó, 72 h sem internet. Resultado: CA6 e CA7 medidos.
- [ ] T6 Confirmar licença de cada lista (HaGeZi, URLhaus, StevenBlack) e de cada upstream. Resultado: lista de fontes sem "não verificado" (R6).
- [ ] T7 Confirmar se o AdGuard Home e o Blocky aceitam encaminhamento condicional, domínio canário e resposta a `resolver.arpa`. Resultado: tabela de capacidades.

## Fase 2 — Núcleo

- [ ] T8 Escrever o esquema neutro de política (`dns:`) e propor a seção ao dono do contrato do tenant (`gestao/configuracao-como-codigo`). Resultado: PR de esquema aceito lá.
- [ ] T9 Escrever o renderizador para dois backends e o teste de equivalência. Resultado: CA3.
- [ ] T10 Escrever o detector de deriva e o alerta. Resultado: CA3, parte de deriva.
- [ ] T11 Escrever a configuração do Unbound (DNSSEC, `serve-expired`, RPZ de malware) e o encaminhamento dos DCs ao Unbound. Resultado: CA1 passa.
- [ ] T12 Escrever as regras nftables de saída 53 e 853 e a lista de DoH, entregues por `estacao/politicas-da-estacao`. Resultado: CA2 no ambiente completo.
- [ ] T13 Escrever o baixador de listas com modo auditoria, hash quando houver e espelho opcional do consórcio. Resultado: CA4.
- [ ] T14 Configurar retenção de 30 dias e agregados de 13 meses e o script de verificação. Resultado: CA5, parte técnica.
- [ ] T15 Enviar logs ao SIEM e escrever as 4 regras de detecção. Resultado: CA8 com `seguranca/deteccao-e-resposta`.
- [ ] T16 Escrever o perfil da edição Escolar (3 grupos, padrão restritivo, exceção pedagógica com validade, falha fechada) com política central e cache local. Resultado: CA9. Alinhar com `setores/perfil-escola` e `estacao/edicoes-e-ambiente-grafico`.

## Fase 3 — Aprovações e jurídico

- [ ] T17 `[humano]` Dono decide a pergunta em aberto 1 (filtro padrão) com T1 a T3 e com o estudo de dimensionamento. Responde também a pergunta 2 (detalhe da edição Escolar).
- [x] T17a Passar os valores do estudo da #51 para a tabela de dimensionamento do plano (R15, CA12). Falta `[humano]`: confirmar as premissas com tráfego real de uma onda piloto em Betim.
- [ ] T17b Preencher a tabela de dimensionamento P, M, G e Escolar com o estudo e confirmar por teste de carga (CA12).
- [ ] T18 `[humano]` Encarregado de dados ratifica retenção, anonimização e o texto da política de uso aceitável (CA5).
- [ ] T19 `[humano]` Parecer jurídico sobre: ECA Digital e o escopo da Estação Beta; guarda de registros DNS em consórcio com rede e AS próprios.
- [ ] T20 `[humano]` Levantar com RNP, Serpro, Dataprev e empresas estaduais se existe resolvedor público do governo usável como upstream.
- [ ] T21 `[humano]` Ratificar as metas de reinício (60 s) e failover (5 s).
- [ ] T22 `[humano]` Aprovar a secretaria que decide perfil além do conservador, no piloto de escola.

## Fase 4 — Entrega

- [ ] T23 Escrever o runbook do DNS: ordem de subida (Unbound, diretório, filtro), falha aberta e fechada, exceção temporária, troca de backend.
- [ ] T24 Atualizar as linhas de DNS de `servidores/servidor-de-aplicacao` e do papel Rede com as camadas e o ajuste "porte P".
- [ ] T25 Registrar os resultados e fechar as perguntas respondidas na spec.
