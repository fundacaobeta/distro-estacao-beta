# Tarefas — estacao/navegador-gerenciado

## Fase 0: medição e prova de conceito

- [ ] T1 Verificar no pacote Chromium da base o caminho das políticas gerenciadas e o nome e o caminho do arquivo `initial_preferences`. Resultado: caminhos registrados no plano.
- [ ] T2 Provar que o pacote instala a extensão de tema por política em VM, com a extensão servida de um servidor de teste (`update_url`). Resultado: tema aplicado e usuário sem como removê-lo.
- [ ] T3 Medir em máquina real de 2 GB o Chromium com os 3 sites de governo da #60. Resultado: número registrado ao lado de 665 MiB.
- [ ] T4 Medir o atraso entre a correção de segurança upstream do Chromium e a chegada ao pacote da base. Resultado: dias de atraso por correção, em pelo menos 3 correções recentes.
- [ ] T5 [humano] Dono decide a hospedagem da extensão de tema e a contingência se a base atrasar correção. Resultado: comentário "Decisão do dono" na #6 e ADR atualizada.

## Fase 1: gerador e política base

- [ ] T6 Especificar o trecho "navegador" do esquema junto com `gestao/configuracao-como-codigo`. Resultado: JSON Schema do trecho versionado.
- [ ] T7 Escrever o gerador determinístico. Resultado: mesma entrada, mesmos bytes, em dois runs.
- [ ] T8 Escrever o conjunto base de políticas do núcleo (telemetria, sincronização, DoH, extensões, anônimo, proxy). Resultado: arquivos gerados sem erro no `chrome://policy`.
- [ ] T9 Escrever os testes estáticos (JSON válido, nomes oficiais, unicidade com Conftest). Resultado: CI vermelha com uma política duplicada plantada.
- [ ] T10 Implementar a personalização: página inicial, favoritos gerenciados e `initial_preferences`. Resultado: primeira execução em VM mostra a página da Beta e os favoritos.
- [ ] T11 Publicar a extensão de tema com nome e arte próprios, conforme `estacao/edicoes-e-ambiente-grafico`. Resultado: tema forçado em VM.
- [ ] T12 Gerar `/etc/estacao-beta/navegador.origem.json`. Resultado: lista a camada de cada chave.

## Fase 2: variantes e exceções

- [ ] T13 Implementar a camada da edição Escolar (anônimo bloqueado, lista curta). Resultado: CA8 passa em VM.
- [ ] T14 Implementar certificados: AC interna, ACs ICP-Brasil e registro do módulo PKCS#11 no NSS. Resultado: VM acessa um site com AC interna e reconhece um token de teste.
- [ ] T15 [humano] Fornecer um token ICP-Brasil e um site de teste com Kerberos. Resultado: ambiente de teste funcionando.
- [ ] T16 Verificar que nenhuma edição instala o Firefox e que a lista de sistemas legados aponta para `aplicativos/compatibilidade-windows`. Resultado: CA9.
- [ ] T17 Implementar a regra de interseção em máquina compartilhada. Resultado: CA10 passa.
- [ ] T18 Implementar a lista de web apps de M365 e Google, condicionada ao órgão ter a licença, com dono e teste periódico. Resultado: atalhos criados em VM de órgão de teste.
- [ ] T19 Escrever a automação de comportamento (cinco tentativas). Resultado: relatório por variante.

## Fase 3: sustentação

- [ ] T20 Colocar o teste de `chrome://policy` na CI a cada versão do pacote no canal de teste. Resultado: CI falha se uma política some ou gera erro.
- [ ] T21 Integrar o estado do navegador ao relatório de conformidade de `gestao/inventario-auditoria-lgpd`. Resultado: relatório com o estado de cada máquina da onda piloto.
- [ ] T22 [humano] Aprovar o catálogo inicial de extensões e web apps. Resultado: lista aprovada com ID e versão.
- [ ] T23 Implementar o gate de CI do prazo de correção do Chromium (`estacao/prazo-de-correcao-do-chromium`): compara a versão da imagem com a do upstream e falha após 7 dias (48 horas se explorada, 30 dias sem correção de segurança), com aviso no painel da TI. Resultado: gate verde em imagem em dia e vermelho em imagem atrasada simulada.
