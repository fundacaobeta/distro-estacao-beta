# Tarefas — setores/perfil-saude-e-assistencia

Legenda: `[humano]` exige pessoa (campo, aprovação, jurídico, hardware físico).

## Fase 0: levantamento e prova de conceito
- [ ] T1 Levantar os sistemas de saúde e de assistência usados no município-piloto, com requisitos de navegador, Java e certificado. Resultado: lista priorizada com status. Entrevistas e acesso: [humano].
- [ ] T2 PoC do e-SUS PEC num servidor Linux de teste, com cliente em Chromium na estação de teste. Resultado: instalação e uso documentados.
- [ ] T3 PoC do Weasis com um estudo DICOM de teste. Resultado: aprovar ou descartar.
- [ ] T4 PoC do Jitsi Meet pelo navegador. Resultado: chamada de teste.
- [ ] T5 Teste de impressão de receita, etiqueta e cartão em lote de impressoras do município. Resultado: percentual com sucesso. Impressoras físicas: [humano].
- [ ] T6 Levantar requisitos do SUAS e do CadÚnico. Resultado: nota por sistema. Campo: [humano].

## Fase 1: definição
- [ ] T7 Decidir o momento de entrada em saúde (depois do primeiro piloto) e a separação dos perfis. [humano]
- [ ] T8 Definir os papéis e as políticas por papel (recepção, consultório, vacina, atendimento, campo). Resultado: arquivos declarativos no formato de `estacao/instalador-e-provisionamento`.
- [ ] T9 Definir os requisitos LGPD de acesso e auditoria para dado sensível, com `gestao/inventario-auditoria-lgpd`. Resultado: lista de eventos e de papéis. Revisão jurídica: [humano].
- [ ] T10 Escrever o procedimento de contingência em papel e de estação reserva. Resultado: documento de uma página por unidade. Aprovação: [humano].
- [ ] T11 Decidir nobreak obrigatório nos requisitos de hardware. [humano]

## Fase 2: implementação
- [ ] T12 Implementar os perfis Saúde e Assistência. Resultado: instalação limpa por papel.
- [ ] T13 Política de bloqueio de mídia removível e de sessão sem dado local. Resultado: testes de CA6 passando.
- [ ] T14 Integrar a assinatura A3 do perfil usando a pilha de `aplicativos/certificados-e-assinatura`. Resultado: receita de teste validada no Verificador do ITI.
- [ ] T15 Registrar os sistemas do piloto na matriz de `aplicativos/compatibilidade-windows`. Resultado: registros com evidência.
- [ ] T16 Imagem e documentação do servidor do PEC com backup. Resultado: receita de instalação e restauração testada.
- [ ] T17 Atualização em janela fora do atendimento com rollback automático. Resultado: tempo de rollback medido (alvo inicial: 15 minutos).

## Fase 3: piloto
- [ ] T18 Exercício de falha e troca por estação reserva numa unidade, com tempos medidos (alvo inicial: 30 minutos). [humano]
- [ ] T19 Piloto numa unidade, depois do primeiro piloto de outro setor. [humano]
- [ ] T20 Abrir issues upstream para falhas dos apps ArtCraft encontradas no perfil. Publicação só com aprovação do dono. [humano]
- [ ] T21 Decidir sobre operar o servidor do PEC como serviço, com a spec `produto/operacao-gerenciada`. [humano]
