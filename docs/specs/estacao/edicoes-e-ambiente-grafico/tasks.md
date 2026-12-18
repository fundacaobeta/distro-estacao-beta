# Tarefas — estacao/edicoes-e-ambiente-grafico

## Fase 0: medição e prova de conceito

- [ ] T1 Repetir a medição de RAM da #60 com sessão completa (inclusive LXQt) em VM x86-64 com systemd e serviços de sistema. Resultado: tabela de RAM ociosa por desktop, com os mesmos candidatos da #60.
- [ ] T2 [humano] Rodar o roteiro de RAM, login e OOM de 8 horas em máquinas reais de 2 GB (E1) e de 4 GB (E2). Resultado: planilha por máquina e por desktop.
- [ ] T3 Montar a imagem de teste da Lite com Chromium e WordCraft. Resultado: soma medida de sessão, navegador (3 sites), agentes e WordCraft, comparada com 1,13 a 1,17 GB da #60.
- [ ] T4 Medir a diferença de Chromium e Firefox ESR na máquina real. Resultado: tabela com a referência de 665 MiB contra 1.155 MiB.
- [ ] T5 Prototipar os layouts Clássico e Moderno em Plasma e na sessão leve. Resultado: captura de tela e lista de componentes.
- [ ] T6 [humano] Submeter ao jurídico a consulta sobre marca, trade dress e código GPL do Zorin. Resultado: parecer registrado.
- [ ] T7 Conferir o arquivo de licença de Taquoma, Springald, Hindoe UI, Fauxdana, Intos, Outfit Gothic e Smack Dab. Resultado: tabela de licenças com URL e sha256.

## Fase 1: decisão do ambiente gráfico

- [ ] T8 Consolidar o relatório: RAM livre, login, facilidade de travar a interface por política, layout, mesa digitalizadora, Orca e custo de manutenção por desktop. Resultado: recomendação (a), (b) ou (c).
- [ ] T9 [humano] O dono aceita decidir pelos números e escolhe a combinação. Resultado: comentário "Decisão do dono" na #21.
- [ ] T10 Redigir o ADR de ambiente gráfico a partir do relatório. Resultado: ADR em `docs/adr/estacao/` com status "proposto".
- [ ] T11 Escrever a política de GPU legada (NVIDIA 580/nouveau, Intel antigo). Resultado: documento com a regra que o instalador aplica.

## Fase 2: implementação

- [ ] T12 Criar o pacote de fontes com o mapa Microsoft para substituta. Resultado: `fc-match Calibri` retorna Carlito, `fc-match Cambria` retorna Caladea, e o mesmo teste passa para cada fonte empacotada.
- [ ] T13 Empacotar só as fontes substitutas com licença aprovada em T7 e [humano] aprovar a lista. Resultado: pacote com avisos de copyright e tabela de licenças.
- [ ] T14 Repetir o teste de layout do corpus de 99 DOCX com as fontes da imagem. Resultado: paginação igual à régua ≥ 67%, com o valor medido registrado.
- [ ] T15 Implementar o tema Beta (nome, ícones e arte próprios) nas sessões de todas as edições. Resultado: captura de tela por edição e teste de CI de regressão visual.
- [ ] T16 Implementar o seletor de layout (Clássico, Moderno) com o inicial definido por perfil. Resultado: troca de layout sem reiniciar a sessão, em uma VM por edição.
- [ ] T17b Definir com `setores/perfil-escola` e `servidores/dns-e-filtragem` o perfil de laboratório e o filtro mais restrito da edição Escolar. Resultado: consulta a domínio bloqueado só na Escolar falha nela e passa na Comum, em VM.
- [ ] T17 Aplicar as políticas de travar interface com `estacao/politicas-da-estacao`. Resultado: o usuário comum não consegue desfazer papel de parede, bloqueio e painel pela interface.
- [ ] T18 Teste de acessibilidade com Orca, lupa e alto contraste, incluindo o instalador. Resultado: matriz preenchida.
- [ ] T19 [humano] Teste de acessibilidade com usuário real de leitor de tela. Resultado: relatório do usuário.
- [ ] T20 [humano] Teste de usabilidade com N ≥ 10 servidores em duas ou três prefeituras. Resultado: erros e tempo por ambiente.

## Fase 3: sustentação

- [ ] T21 Registrar o custo de QA por desktop adicional com base nas horas reais. Resultado: número por ciclo no relatório.
- [ ] T22 [humano] Decidir sobre as Core Fonts com base no parecer jurídico. Resultado: comentário na #38 e ajuste da spec.
- [ ] T23 Definir o dono do tema por versão do desktop: a IA mantém, uma pessoa aprova. Resultado: linha no runbook.
